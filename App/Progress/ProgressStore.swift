import Foundation
import Observation
import ProgressKit
import SwiftData

/// Persists progress with SwiftData and publishes an immutable snapshot for the UI.
@Observable
final class ProgressStore {
    private let context: ModelContext
    private(set) var snapshot = ProgressSnapshot.empty
    private(set) var lastError: String?

    init(container: ModelContainer) {
        context = ModelContext(container)
        context.autosaveEnabled = false
        reload()
    }

    /// `~/Library/Application Support/LinuxCourse/Progress.store` (the app is not sandboxed).
    static func makeContainer(inMemory: Bool = false) throws -> ModelContainer {
        let schema = Schema([LessonProgress.self, ExerciseProgress.self, LabConsent.self])
        if inMemory {
            return try ModelContainer(for: schema, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        }
        let folder = URL.applicationSupportDirectory.appending(path: "LinuxCourse", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return try ModelContainer(for: schema, configurations: ModelConfiguration(url: folder.appending(path: "Progress.store")))
    }

    func markOpened(lessonID: String, at date: Date = .now) {
        if let record = lessonRecord(lessonID) {
            record.lastOpenedAt = date
        } else {
            context.insert(LessonProgress(lessonID: lessonID, openedAt: date))
        }
        save()
    }

    func recordAttempt(lessonID: String, exerciseID: String) {
        exerciseRecord(lessonID: lessonID, exerciseID: exerciseID).attempts += 1
        save()
    }

    /// Records a pass and marks the lesson complete when every exercise has passed.
    func recordPass(lessonID: String, exerciseID: String, allExerciseIDs: [String], at date: Date = .now) {
        let record = exerciseRecord(lessonID: lessonID, exerciseID: exerciseID)
        if record.passedAt == nil { record.passedAt = date }
        let passed = Set(allExerciseIDs.filter { id in
            id == exerciseID || snapshot.isPassed(lessonID: lessonID, exerciseID: id)
        })
        if passed.count == allExerciseIDs.count {
            let lesson = lessonRecord(lessonID) ?? {
                let created = LessonProgress(lessonID: lessonID, openedAt: date)
                context.insert(created)
                return created
            }()
            if lesson.completedAt == nil { lesson.completedAt = date }
        }
        save()
    }

    func revealHint(lessonID: String, exerciseID: String, total: Int) {
        let record = exerciseRecord(lessonID: lessonID, exerciseID: exerciseID)
        record.hintsRevealed = min(total, record.hintsRevealed + 1)
        save()
    }

    func hasConsent(key: String) -> Bool {
        let descriptor = FetchDescriptor<LabConsent>(predicate: #Predicate { $0.key == key })
        return ((try? context.fetchCount(descriptor)) ?? 0) > 0
    }

    func grantConsent(key: String) {
        guard !hasConsent(key: key) else { return }
        context.insert(LabConsent(key: key, grantedAt: .now))
        save()
    }

    /// "Reset Everything" with "Also clear my progress" ticked.
    func clearAll() {
        do {
            try context.delete(model: LessonProgress.self)
            try context.delete(model: ExerciseProgress.self)
            try context.delete(model: LabConsent.self)
        } catch {
            lastError = error.localizedDescription
        }
        save()
    }

    // MARK: - Private

    private func lessonRecord(_ lessonID: String) -> LessonProgress? {
        let descriptor = FetchDescriptor<LessonProgress>(predicate: #Predicate { $0.lessonID == lessonID })
        return try? context.fetch(descriptor).first
    }

    private func exerciseRecord(lessonID: String, exerciseID: String) -> ExerciseProgress {
        let key = ProgressSnapshot.key(lessonID: lessonID, exerciseID: exerciseID)
        let descriptor = FetchDescriptor<ExerciseProgress>(predicate: #Predicate { $0.key == key })
        if let existing = try? context.fetch(descriptor).first { return existing }
        let created = ExerciseProgress(lessonID: lessonID, exerciseID: exerciseID)
        context.insert(created)
        return created
    }

    private func save() {
        do {
            try context.save()
            lastError = nil
        } catch {
            lastError = error.localizedDescription
        }
        reload()
    }

    private func reload() {
        let lessons = (try? context.fetch(FetchDescriptor<LessonProgress>())) ?? []
        let exercises = (try? context.fetch(FetchDescriptor<ExerciseProgress>())) ?? []
        snapshot = ProgressSnapshot(
            lessons: lessons.map { .init(lessonID: $0.lessonID, lastOpenedAt: $0.lastOpenedAt, completedAt: $0.completedAt) },
            exercises: exercises.map {
                .init(lessonID: $0.lessonID, exerciseID: $0.exerciseID, attempts: $0.attempts,
                      hintsRevealed: $0.hintsRevealed, passedAt: $0.passedAt)
            }
        )
    }
}
