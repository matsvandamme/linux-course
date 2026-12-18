import Foundation

/// An immutable, Sendable view of the learner's progress, produced by the app's SwiftData store.
public struct ProgressSnapshot: Sendable, Equatable {
    public struct LessonRecord: Sendable, Equatable {
        public var lessonID: String
        public var lastOpenedAt: Date
        public var completedAt: Date?

        public init(lessonID: String, lastOpenedAt: Date, completedAt: Date? = nil) {
            self.lessonID = lessonID
            self.lastOpenedAt = lastOpenedAt
            self.completedAt = completedAt
        }
    }

    public struct ExerciseRecord: Sendable, Equatable {
        public var lessonID: String
        public var exerciseID: String
        public var attempts: Int
        public var hintsRevealed: Int
        public var passedAt: Date?

        public init(lessonID: String, exerciseID: String, attempts: Int = 0, hintsRevealed: Int = 0, passedAt: Date? = nil) {
            self.lessonID = lessonID
            self.exerciseID = exerciseID
            self.attempts = attempts
            self.hintsRevealed = hintsRevealed
            self.passedAt = passedAt
        }

        public var key: String { ProgressSnapshot.key(lessonID: lessonID, exerciseID: exerciseID) }
    }

    public var lessons: [String: LessonRecord]
    public var exercises: [String: ExerciseRecord]

    public init(lessons: [LessonRecord] = [], exercises: [ExerciseRecord] = []) {
        self.lessons = Dictionary(lessons.map { ($0.lessonID, $0) }, uniquingKeysWith: { $1 })
        self.exercises = Dictionary(exercises.map { ($0.key, $0) }, uniquingKeysWith: { $1 })
    }

    public static let empty = ProgressSnapshot()

    public static func key(lessonID: String, exerciseID: String) -> String { "\(lessonID)/\(exerciseID)" }

    public func isPassed(lessonID: String, exerciseID: String) -> Bool {
        exercises[Self.key(lessonID: lessonID, exerciseID: exerciseID)]?.passedAt != nil
    }

    public func hintsRevealed(lessonID: String, exerciseID: String) -> Int {
        exercises[Self.key(lessonID: lessonID, exerciseID: exerciseID)]?.hintsRevealed ?? 0
    }

    public func isCompleted(lessonID: String) -> Bool { lessons[lessonID]?.completedAt != nil }

    /// Dates on which an exercise was passed, for the streak.
    public var activityDates: [Date] { exercises.values.compactMap(\.passedAt) }
}

/// Lesson-level status shown as ○ / ◐ / ✓.
public enum LessonStatus: Sendable, Equatable {
    case notStarted
    case inProgress(passed: Int, total: Int)
    case completed
}

/// Progress arithmetic over a list of lessons, independent of how lessons are modelled.
public struct ProgressSummary: Sendable {
    public struct LessonOutline: Sendable, Equatable {
        public var id: String
        public var exerciseIDs: [String]

        public init(id: String, exerciseIDs: [String]) {
            self.id = id
            self.exerciseIDs = exerciseIDs
        }
    }

    public var snapshot: ProgressSnapshot

    public init(snapshot: ProgressSnapshot) {
        self.snapshot = snapshot
    }

    public func status(of lesson: LessonOutline) -> LessonStatus {
        let passed = lesson.exerciseIDs.filter { snapshot.isPassed(lessonID: lesson.id, exerciseID: $0) }.count
        if passed == lesson.exerciseIDs.count, passed > 0 { return .completed }
        if passed > 0 || snapshot.lessons[lesson.id] != nil { return .inProgress(passed: passed, total: lesson.exerciseIDs.count) }
        return .notStarted
    }

    /// Fraction of exercises passed across `lessons` (0 when there are none).
    public func fraction(of lessons: [LessonOutline]) -> Double {
        let total = lessons.reduce(0) { $0 + $1.exerciseIDs.count }
        guard total > 0 else { return 0 }
        let passed = lessons.reduce(0) { sum, lesson in
            sum + lesson.exerciseIDs.filter { snapshot.isPassed(lessonID: lesson.id, exerciseID: $0) }.count
        }
        return Double(passed) / Double(total)
    }

    public func completedCount(of lessons: [LessonOutline]) -> Int {
        lessons.filter { status(of: $0) == .completed }.count
    }

    /// "Continue where you left off": the most recently opened unfinished lesson, otherwise the first
    /// unfinished lesson in teaching order; `nil` when everything is complete.
    public func lessonToContinue(in ordered: [LessonOutline]) -> String? {
        let unfinished = ordered.filter { status(of: $0) != .completed }
        let recent = unfinished
            .compactMap { lesson in snapshot.lessons[lesson.id].map { (lesson.id, $0.lastOpenedAt) } }
            .max { $0.1 < $1.1 }
        return recent?.0 ?? unfinished.first?.id
    }

    /// The next `limit` unfinished lessons in teaching order ("Up next").
    public func upNext(in ordered: [LessonOutline], limit: Int) -> [String] {
        Array(ordered.filter { status(of: $0) != .completed }.prefix(limit).map(\.id))
    }
}
