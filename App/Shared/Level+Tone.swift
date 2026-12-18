import CourseKit
import DesignSystem

extension Level {
    /// The level's colour identity from the design system.
    var tone: LevelTone { LevelTone(rawValue: rawValue) ?? .beginner }
}
