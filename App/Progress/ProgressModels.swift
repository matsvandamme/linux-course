import Foundation
import SwiftData

// SwiftData records (docs/ARCHITECTURE.md §12). Only this file and ProgressStore touch SwiftData;
// everything else works with ProgressKit's Sendable ProgressSnapshot.

@Model
final class LessonProgress {
    @Attribute(.unique) var lessonID: String
    var firstOpenedAt: Date
    var lastOpenedAt: Date
    var completedAt: Date?

    init(lessonID: String, openedAt: Date) {
        self.lessonID = lessonID
        self.firstOpenedAt = openedAt
        self.lastOpenedAt = openedAt
    }
}

@Model
final class ExerciseProgress {
    /// "<lessonID>/<exerciseID>"
    @Attribute(.unique) var key: String
    var lessonID: String
    var exerciseID: String
    var attempts: Int
    var hintsRevealed: Int
    var passedAt: Date?

    init(lessonID: String, exerciseID: String) {
        self.key = "\(lessonID)/\(exerciseID)"
        self.lessonID = lessonID
        self.exerciseID = exerciseID
        self.attempts = 0
        self.hintsRevealed = 0
    }
}

@Model
final class LabConsent {
    /// "<lessonID>/<sorted capabilities>"
    @Attribute(.unique) var key: String
    var grantedAt: Date

    init(key: String, grantedAt: Date) {
        self.key = key
        self.grantedAt = grantedAt
    }
}
