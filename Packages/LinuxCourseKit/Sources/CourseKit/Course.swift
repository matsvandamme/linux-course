import Foundation

/// The fully loaded course: outline plus every written lesson.
public struct Course: Sendable {
    public var levels: [CourseLevel]
    public private(set) var lessonsByID: [String: Lesson]

    public init(levels: [CourseLevel], lessons: [Lesson]) {
        self.levels = levels
        self.lessonsByID = Dictionary(lessons.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    public var modules: [CourseModule] { levels.flatMap(\.modules) }

    /// Every written lesson in teaching order.
    public var orderedLessons: [Lesson] {
        modules.flatMap { $0.lessonIDs.compactMap { lessonsByID[$0] } }
    }

    public func lesson(id: String) -> Lesson? { lessonsByID[id] }

    public func module(id: String) -> CourseModule? { modules.first { $0.id == id } }

    public func lessons(in module: CourseModule) -> [Lesson] {
        module.lessonIDs.compactMap { lessonsByID[$0] }
    }

    public func lessons(in level: Level) -> [Lesson] {
        levels.first { $0.level == level }.map { $0.modules.flatMap(lessons(in:)) } ?? []
    }

    /// The lesson that follows `id` in teaching order, crossing module boundaries.
    public func lesson(after id: String) -> Lesson? {
        let all = orderedLessons
        guard let index = all.firstIndex(where: { $0.id == id }), index + 1 < all.count else { return nil }
        return all[index + 1]
    }

    public func lesson(before id: String) -> Lesson? {
        let all = orderedLessons
        guard let index = all.firstIndex(where: { $0.id == id }), index > 0 else { return nil }
        return all[index - 1]
    }
}

public struct CourseLevel: Sendable, Identifiable, Hashable {
    public var level: Level
    public var modules: [CourseModule]
    public var id: Level { level }
}

public struct CourseModule: Sendable, Identifiable, Hashable {
    public var id: String
    public var level: Level
    public var title: String
    public var symbol: String
    public var summary: String
    /// Full lesson ids (`module.slug`) of the written lessons, in teaching order.
    public var lessonIDs: [String]
    /// How many lessons the outline plans for this module (written or not).
    public var plannedLessonCount: Int = 0
}

public struct Lesson: Sendable, Identifiable, Hashable {
    public var manifest: LessonManifest
    /// Folder holding `lesson.json`, `lesson.md`, scripts.
    public var directory: URL
    public var markdown: String

    public init(manifest: LessonManifest, directory: URL, markdown: String) {
        self.manifest = manifest
        self.directory = directory
        self.markdown = markdown
    }

    public var id: String { manifest.id }
    public var title: String { manifest.title }
    public var level: Level { manifest.level }
    public var moduleID: String { manifest.module }
    public var exercises: [Exercise] { manifest.exercises }

    /// Workspace convention from ARCHITECTURE.md §11.3.
    public var workspacePath: String { "/home/learner/lessons/\(manifest.slug)" }

    public func scriptURL(_ relativePath: String) -> URL {
        directory.appending(path: relativePath, directoryHint: .notDirectory)
    }

    public var resetScriptURL: URL { directory.appending(path: "reset.sh", directoryHint: .notDirectory) }

    public static func == (lhs: Lesson, rhs: Lesson) -> Bool { lhs.id == rhs.id && lhs.manifest == rhs.manifest }
    public func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
