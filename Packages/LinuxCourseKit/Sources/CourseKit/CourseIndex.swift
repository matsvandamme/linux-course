import Foundation

/// The decoded form of `Content/course.json`: the ordered outline of the course.
public struct CourseIndex: Sendable, Codable, Equatable {
    public var schemaVersion: Int
    public var levels: [LevelEntry]

    public struct LevelEntry: Sendable, Codable, Equatable {
        public var id: Level
        public var modules: [ModuleEntry]
    }

    public struct ModuleEntry: Sendable, Codable, Equatable {
        public var id: String
        public var title: String
        /// SF Symbol name shown in the sidebar.
        public var symbol: String
        public var summary: String
        /// Lesson slugs in teaching order. Empty while a module is planned but not yet written.
        public var lessons: [String]
    }

    public static let supportedSchemaVersion = 1
}
