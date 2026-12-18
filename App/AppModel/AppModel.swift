import ContainerKit
import CourseKit
import Foundation
import Observation
import ProgressKit
import SwiftUI

/// App-wide state and actions. UI state, so it lives on the main actor; Docker work happens in
/// `ContainerService`, an actor, so nothing here blocks the main thread.
@Observable
final class AppModel {
    // Content and services
    let course: Course?
    let contentError: String?
    let service: ContainerService?
    let progress: ProgressStore
    let terminal = TerminalController()

    // Setup
    private(set) var phase: AppPhase = .loading
    private(set) var engine: EngineStatus?
    private(set) var imageStatus: ImageStatus?
    private(set) var buildState: BuildState = .idle
    private(set) var isCheckingEngine = false
    private(set) var containerState: ContainerState = .stopped

    // Navigation
    var sidebarSelection: SidebarItem? = .dashboard
    var selectedLessonID: String? {
        didSet { if selectedLessonID != oldValue { lessonSelectionChanged(previous: oldValue) } }
    }
    /// The exercise card that last had focus; ⌘↩ checks it.
    var focusedExerciseID: String?
    /// Set when a keyboard command acts on an exercise, so the lesson scrolls its card into view.
    var scrollTargetExerciseID: String?

    // Exercises and labs
    private(set) var exerciseStates: [String: ExerciseRunState] = [:]
    private(set) var passAnimationCount: [String: Int] = [:]
    var pendingConsentLesson: Lesson?
    var confirmResetLesson = false
    var confirmResetEverything = false
    private(set) var activeContainer: String?
    var alertMessage: String?

    @ObservationIgnored private var stateTask: Task<Void, Never>?
    @ObservationIgnored private var buildTask: Task<Void, Never>?
    @ObservationIgnored private var lessonTask: Task<Void, Never>?

    static let onboardingKey = "hasCompletedOnboarding"

    init(progress: ProgressStore, defaults: UserDefaults = .standard) {
        self.progress = progress
        self.defaults = defaults
        var course: Course?
        var contentError: String?
        if let root = BundledResources.content {
            do { course = try CourseLoader(root: root).load() } catch { contentError = error.description }
        } else {
            contentError = "The course content is missing from the app."
        }
        self.course = course
        self.contentError = contentError
        if let configuration = try? BundledResources.containerConfiguration() {
            service = ContainerService(runner: FoundationProcessRunner(), configuration: configuration)
        } else {
            service = nil
        }
    }

    @ObservationIgnored private let defaults: UserDefaults
    var hasCompletedOnboarding: Bool {
        get { defaults.bool(forKey: Self.onboardingKey) }
        set { defaults.set(newValue, forKey: Self.onboardingKey) }
    }

    // MARK: - Launch and setup

    /// Decides where the window starts. Never throws: every failure becomes a designed screen.
    func bootstrap() async {
        guard phase == .loading else { return }
        observeContainerState()
        guard hasCompletedOnboarding else {
            phase = .onboarding(.welcome)
            return
        }
        await refreshEngine()
        if case .ready = engine, imageStatus == .ready {
            phase = .main
            await startEnvironment()
        } else {
            phase = .setup
        }
    }

    func advanceOnboarding(to step: OnboardingStep) {
        phase = .onboarding(step)
        if step == .docker { Task { await refreshEngine() } }
    }

    func refreshEngine() async {
        guard let service else {
            engine = .notInstalled
            return
        }
        isCheckingEngine = true
        defer { isCheckingEngine = false }
        engine = await service.engineStatus()
        if case .ready = engine {
            imageStatus = try? await service.imageStatus()
        }
    }

    var engineIsReady: Bool {
        if case .ready = engine { true } else { false }
    }

    func buildImage() {
        guard let service, buildTask == nil else { return }
        buildState = .building(BuildProgress(step: 0, totalSteps: 0, message: "Preparing…", logLine: ""))
        buildTask = Task {
            defer { buildTask = nil }
            var log: [String] = []
            do {
                for try await progress in service.buildImage() {
                    log = Array((log + [progress.logLine]).suffix(400))
                    buildState = .building(progress)
                }
                imageStatus = .ready
                buildState = .finished
            } catch {
                let step: String
                if case .building(let progress) = buildState, progress.totalSteps > 0 {
                    step = "step \(progress.step) of \(progress.totalSteps)"
                } else {
                    step = "the first step"
                }
                buildState = .failed(step: step, details: (log + ["", String(describing: error)]).joined(separator: "\n"))
            }
        }
    }

    func cancelBuild() {
        buildTask?.cancel()
        buildTask = nil
        buildState = .idle
    }

    /// Leaves onboarding or the setup screen for the course.
    func finishSetup() {
        hasCompletedOnboarding = true
        phase = .main
        Task { await startEnvironment() }
    }

    // MARK: - Environment

    private func observeContainerState() {
        guard let service, stateTask == nil else { return }
        stateTask = Task {
            for await state in service.stateUpdates {
                containerState = state
                if state == .ready { connectTerminalIfNeeded() }
            }
        }
    }

    func startEnvironment() async {
        guard let service else { return }
        do {
            try await service.startEnvironment()
            if let lesson = selectedLesson { await prepareLesson(lesson) } else { connectTerminalIfNeeded() }
        } catch {
            alertMessage = "Your Linux environment couldn't start. \(error)"
        }
    }

    func stopEnvironment() async {
        guard let service else { return }
        terminal.disconnect()
        try? await service.stopEnvironment()
    }

    func toggleEnvironment() {
        Task {
            if containerState == .ready { await stopEnvironment() } else { await startEnvironment() }
        }
    }

    /// Stops the learner container when the app quits (bounded by Docker's 3 s stop timeout).
    func shutdown() async {
        terminal.disconnect()
        try? await service?.stopEnvironment()
    }

    private func connectTerminalIfNeeded() {
        guard let service else { return }
        let container = activeContainer ?? service.configuration.learnerContainer
        if case .running(let current) = terminal.session, current == container { return }
        Task {
            guard let launch = try? await service.terminalLaunch(container: container) else { return }
            await service.endDetachedTerminalShells(in: container)
            terminal.connect(launch, container: container)
        }
    }

    func reconnectTerminal() {
        terminal.disconnect()
        connectTerminalIfNeeded()
    }

    // MARK: - Course navigation

    var selectedLesson: Lesson? { selectedLessonID.flatMap { course?.lesson(id: $0) } }

    var selectedModule: CourseModule? {
        if case .module(let id) = sidebarSelection { return course?.module(id: id) }
        return nil
    }

    func open(lessonID: String) {
        guard let lesson = course?.lesson(id: lessonID) else { return }
        sidebarSelection = .module(lesson.moduleID)
        selectedLessonID = lessonID
    }

    func continueWhereLeftOff() {
        if let id = lessonToContinue { open(lessonID: id) }
    }

    func goToNextLesson() {
        if let id = selectedLessonID, let next = course?.lesson(after: id) { open(lessonID: next.id) }
    }

    func goToPreviousLesson() {
        if let id = selectedLessonID, let previous = course?.lesson(before: id) { open(lessonID: previous.id) }
    }

    func showDashboard() {
        sidebarSelection = .dashboard
        selectedLessonID = nil
    }

    private func lessonSelectionChanged(previous: String?) {
        focusedExerciseID = nil
        lessonTask?.cancel()
        // Leaving a lab lesson stops its lab container (docs/ARCHITECTURE.md §8).
        if let previousLab = previous.flatMap({ course?.lesson(id: $0) })?.manifest.environment.lab,
           previousLab != .standard, previousLab != selectedLesson?.manifest.environment.lab, let service {
            activeContainer = nil
            Task { try? await service.tearDownLab(previousLab) }
            reconnectTerminal()
        }
        guard let lesson = selectedLesson else { return }
        progress.markOpened(lessonID: lesson.id)
        if needsConsent(lesson) {
            pendingConsentLesson = lesson
            return
        }
        lessonTask = Task { await prepareLesson(lesson) }
    }

    /// Starts the lesson's lab (if any), runs setup for unfinished exercises, points the terminal at it.
    private func prepareLesson(_ lesson: Lesson) async {
        guard let service, containerState == .ready || lesson.manifest.environment.lab != .standard else { return }
        let lab = lesson.manifest.environment.lab
        do {
            if lab != .standard {
                guard !needsConsent(lesson) else { return }
                try await service.prepareLab(lab)
            }
            activeContainer = service.containerName(for: lesson)
            reconnectTerminal()
            for exercise in lesson.exercises where !isPassed(exercise, in: lesson) {
                guard !Task.isCancelled else { return }
                setState(.preparing, for: exercise, in: lesson)
                do {
                    try await service.runSetup(exercise, lesson: lesson)
                    setState(.idle, for: exercise, in: lesson)
                } catch {
                    setState(.errored("This exercise couldn't be prepared. Try Reset Lesson."), for: exercise, in: lesson)
                }
            }
        } catch {
            alertMessage = "The lab environment for this lesson couldn't start. \(error)"
        }
    }

    // MARK: - Labs

    static func consentKey(_ lesson: Lesson) -> String {
        "\(lesson.id)/" + lesson.manifest.environment.capabilities.map(\.rawValue).sorted().joined(separator: ",")
    }

    func needsConsent(_ lesson: Lesson) -> Bool {
        !lesson.manifest.environment.capabilities.isEmpty && !progress.hasConsent(key: Self.consentKey(lesson))
    }

    func grantConsent(for lesson: Lesson) {
        progress.grantConsent(key: Self.consentKey(lesson))
        pendingConsentLesson = nil
        if selectedLessonID == lesson.id {
            lessonTask = Task { await prepareLesson(lesson) }
        }
    }

    // MARK: - Exercises

    static func key(_ exercise: Exercise, _ lesson: Lesson) -> String {
        ProgressSnapshot.key(lessonID: lesson.id, exerciseID: exercise.id)
    }

    func state(of exercise: Exercise, in lesson: Lesson) -> ExerciseRunState {
        if let state = exerciseStates[Self.key(exercise, lesson)] { return state }
        return isPassed(exercise, in: lesson) ? .passed("You solved this earlier.") : .idle
    }

    func isPassed(_ exercise: Exercise, in lesson: Lesson) -> Bool {
        progress.snapshot.isPassed(lessonID: lesson.id, exerciseID: exercise.id)
    }

    func passCount(of exercise: Exercise, in lesson: Lesson) -> Int {
        passAnimationCount[Self.key(exercise, lesson)] ?? 0
    }

    private func setState(_ state: ExerciseRunState, for exercise: Exercise, in lesson: Lesson) {
        exerciseStates[Self.key(exercise, lesson)] = state
    }

    /// The exercise ⌘↩ acts on: the focused card, else the first unpassed one.
    var currentExercise: Exercise? {
        guard let lesson = selectedLesson else { return nil }
        if let id = focusedExerciseID, let exercise = lesson.exercises.first(where: { $0.id == id }) { return exercise }
        return lesson.exercises.first { !isPassed($0, in: lesson) } ?? lesson.exercises.last
    }

    var canCheck: Bool {
        guard let lesson = selectedLesson, let exercise = currentExercise else { return false }
        return state(of: exercise, in: lesson) != .checking && containerState == .ready
    }

    func checkCurrentExercise() {
        guard let lesson = selectedLesson, let exercise = currentExercise else { return }
        scrollTargetExerciseID = exercise.id
        check(exercise, in: lesson)
    }

    func check(_ exercise: Exercise, in lesson: Lesson) {
        guard let service, state(of: exercise, in: lesson) != .checking else { return }
        setState(.checking, for: exercise, in: lesson)
        Task {
            let result = await service.runCheck(exercise, lesson: lesson)
            switch result.outcome {
            case .passed:
                progress.recordAttempt(lessonID: lesson.id, exerciseID: exercise.id)
                progress.recordPass(lessonID: lesson.id, exerciseID: exercise.id, allExerciseIDs: lesson.exercises.map(\.id))
                passAnimationCount[Self.key(exercise, lesson), default: 0] += 1
                setState(.passed(result.message.isEmpty ? "Passed." : result.message), for: exercise, in: lesson)
                AccessibilityNotification.Announcement("Passed. \(result.message)").post()
            case .failed:
                progress.recordAttempt(lessonID: lesson.id, exerciseID: exercise.id)
                setState(.failed(result.message), for: exercise, in: lesson)
                AccessibilityNotification.Announcement("Not quite yet. \(result.message)").post()
            case .errored:
                setState(.errored(result.message), for: exercise, in: lesson)
            }
        }
    }

    func hintsRevealed(for exercise: Exercise, in lesson: Lesson) -> Int {
        progress.snapshot.hintsRevealed(lessonID: lesson.id, exerciseID: exercise.id)
    }

    func revealNextHint(for exercise: Exercise, in lesson: Lesson) {
        progress.revealHint(lessonID: lesson.id, exerciseID: exercise.id, total: exercise.hints.count)
    }

    func revealNextHintForCurrentExercise() {
        guard let lesson = selectedLesson, let exercise = currentExercise else { return }
        scrollTargetExerciseID = exercise.id
        revealNextHint(for: exercise, in: lesson)
    }

    // MARK: - Terminal

    func runInTerminal(_ command: String) -> Bool {
        terminal.insert(command)
    }

    func toggleTerminalFocus() {
        if terminal.isFocused {
            terminal.view.window?.makeFirstResponder(nil)
        } else {
            terminal.focus()
        }
    }

    // MARK: - Resets

    func resetLesson() async {
        guard let service, let lesson = selectedLesson else { return }
        for exercise in lesson.exercises { exerciseStates[Self.key(exercise, lesson)] = nil }
        do {
            terminal.disconnect()
            try await service.resetLesson(lesson)
            reconnectTerminal()
        } catch {
            alertMessage = "The lesson couldn't be reset. \(error)"
        }
    }

    func resetEverything(clearProgress: Bool) async {
        guard let service else { return }
        terminal.disconnect()
        exerciseStates = [:]
        if clearProgress { progress.clearAll() }
        do {
            try await service.resetEverything()
            activeContainer = nil
            if let lesson = selectedLesson { await prepareLesson(lesson) } else { connectTerminalIfNeeded() }
        } catch {
            alertMessage = "The environment couldn't be reset. \(error)"
        }
    }

    // MARK: - Progress summaries

    func outlines(for lessons: [Lesson]) -> [ProgressSummary.LessonOutline] {
        lessons.map { .init(id: $0.id, exerciseIDs: $0.exercises.map(\.id)) }
    }

    var summary: ProgressSummary { ProgressSummary(snapshot: progress.snapshot) }

    func status(of lesson: Lesson) -> LessonStatus {
        summary.status(of: .init(id: lesson.id, exerciseIDs: lesson.exercises.map(\.id)))
    }

    func fraction(for level: Level) -> Double {
        summary.fraction(of: outlines(for: course?.lessons(in: level) ?? []))
    }

    func fraction(for module: CourseModule) -> Double {
        summary.fraction(of: outlines(for: course?.lessons(in: module) ?? []))
    }

    var overallFraction: Double {
        summary.fraction(of: outlines(for: course?.orderedLessons ?? []))
    }

    var lessonToContinue: String? {
        summary.lessonToContinue(in: outlines(for: course?.orderedLessons ?? []))
    }

    var upNext: [Lesson] {
        summary.upNext(in: outlines(for: course?.orderedLessons ?? []), limit: 5).compactMap { course?.lesson(id: $0) }
    }

    var streak: Int {
        StreakCalculator().currentStreak(activity: progress.snapshot.activityDates, now: .now)
    }

    var isTodayActive: Bool {
        StreakCalculator().isTodayActive(activity: progress.snapshot.activityDates, now: .now)
    }

    var hasAnyProgress: Bool { !progress.snapshot.exercises.isEmpty || !progress.snapshot.lessons.isEmpty }
}
