import Foundation
import Testing
@testable import CourseKit

/// Builds a throwaway content tree for one lesson, then lets each test break it in one way.
struct ContentFixture {
    let root: URL

    init() throws {
        root = FileManager.default.temporaryDirectory.appending(path: "content-fixture-\(UUID().uuidString)", directoryHint: .isDirectory)
        try write("course.json", Self.courseJSON(lessons: ["meet-the-shell"]))
        try write("beginner/shell-basics/meet-the-shell/lesson.json", Self.lessonJSON())
        try write("beginner/shell-basics/meet-the-shell/lesson.md", "# Meet the shell\n\nIntro.\n\n```console\n$ whoami\nlearner\n```\n\n::exercise[first-commands]\n")
        try write("beginner/shell-basics/meet-the-shell/exercises/first-commands/setup.sh", "set -euo pipefail\n")
        try write("beginner/shell-basics/meet-the-shell/exercises/first-commands/solution.sh", "set -euo pipefail\ntouch ~/hello.txt\n")
        try write("beginner/shell-basics/meet-the-shell/exercises/first-commands/check.sh", "set -uo pipefail\ntest -f /home/learner/hello.txt\n")
    }

    static func courseJSON(lessons: [String], extraModule: Bool = false) -> String {
        let lessonList = lessons.map { "\"\($0)\"" }.joined(separator: ",")
        let extra = extraModule ? #",{"id":"filesystem","title":"The filesystem","symbol":"folder","summary":"Paths.","lessons":[]}"# : ""
        return """
        {"schemaVersion":1,"levels":[
          {"id":"beginner","modules":[{"id":"shell-basics","title":"Shell basics","symbol":"terminal","summary":"First steps.","lessons":[\(lessonList)]}\(extra)]},
          {"id":"intermediate","modules":[]},{"id":"advanced","modules":[]},{"id":"expert","modules":[]}]}
        """
    }

    static func lessonJSON(id: String = "shell-basics.meet-the-shell", title: String = "Meet the shell",
                           prerequisites: [String] = [], exercises: String? = nil, sourcesURL: String = "https://example.com/bash") -> String {
        let defaultExercises = """
        [{"id":"first-commands","title":"Leave a note","prompt":"Create it.","hints":["touch"],
          "setup":"exercises/first-commands/setup.sh","solution":"exercises/first-commands/solution.sh",
          "check":"exercises/first-commands/check.sh","timeoutSeconds":10}]
        """
        let prereqs = prerequisites.map { "\"\($0)\"" }.joined(separator: ",")
        return """
        {"schemaVersion":1,"id":"\(id)","title":"\(title)","level":"beginner","module":"shell-basics",
         "prerequisites":[\(prereqs)],"estimatedMinutes":10,"environment":{"lab":"standard","capabilities":[]},
         "sources":[{"title":"bash(1)","url":"\(sourcesURL)"}],"exercises":\(exercises ?? defaultExercises)}
        """
    }

    func write(_ path: String, _ text: String) throws {
        let url = root.appending(path: path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
    }

    func remove(_ path: String) throws { try FileManager.default.removeItem(at: root.appending(path: path)) }

    func issues() -> [String] { ContentValidator(root: root).validate().map(\.description) }

    let lesson = "beginner/shell-basics/meet-the-shell"
}

struct ContentValidatorTests {
    @Test func aCompleteLessonHasNoIssues() throws {
        let fixture = try ContentFixture()
        #expect(fixture.issues() == [])
        let course = try CourseLoader(root: fixture.root).load()
        #expect(course.orderedLessons.map(\.id) == ["shell-basics.meet-the-shell"])
    }

    @Test func missingMarkdown() throws {
        let fixture = try ContentFixture()
        try fixture.remove("\(fixture.lesson)/lesson.md")
        #expect(fixture.issues() == ["\(fixture.lesson)/lesson.md: missing"])
    }

    @Test func missingManifest() throws {
        let fixture = try ContentFixture()
        try fixture.remove("\(fixture.lesson)/lesson.json")
        #expect(fixture.issues() == ["\(fixture.lesson)/lesson.json: missing"])
    }

    @Test func missingSolutionAndCheckScripts() throws {
        let fixture = try ContentFixture()
        try fixture.remove("\(fixture.lesson)/exercises/first-commands/solution.sh")
        try fixture.remove("\(fixture.lesson)/exercises/first-commands/check.sh")
        let issues = fixture.issues()
        #expect(issues.contains("\(fixture.lesson)/exercises/first-commands/solution.sh: solution script is missing"))
        #expect(issues.contains("\(fixture.lesson)/exercises/first-commands/check.sh: check script is missing"))
    }

    @Test func declaredSetupMustExist() throws {
        let fixture = try ContentFixture()
        try fixture.remove("\(fixture.lesson)/exercises/first-commands/setup.sh")
        #expect(fixture.issues() == ["\(fixture.lesson)/exercises/first-commands/setup.sh: setup script is missing"])
    }

    @Test func unknownPrerequisite() throws {
        let fixture = try ContentFixture()
        try fixture.write("\(fixture.lesson)/lesson.json", ContentFixture.lessonJSON(prerequisites: ["filesystem.hierarchy"]))
        #expect(fixture.issues().contains { $0.contains("prerequisite 'filesystem.hierarchy' of 'shell-basics.meet-the-shell' does not exist") })
    }

    @Test func prerequisiteCycle() throws {
        let fixture = try ContentFixture()
        try fixture.write("course.json", ContentFixture.courseJSON(lessons: ["meet-the-shell", "navigation"]))
        try fixture.write("\(fixture.lesson)/lesson.json", ContentFixture.lessonJSON(prerequisites: ["shell-basics.navigation"]))
        let second = "beginner/shell-basics/navigation"
        try fixture.write("\(second)/lesson.json", ContentFixture.lessonJSON(
            id: "shell-basics.navigation", title: "Navigation", prerequisites: ["shell-basics.meet-the-shell"]))
        try fixture.write("\(second)/lesson.md", "# Navigation\n\n::exercise[first-commands]\n")
        for script in ["setup", "solution"] {
            try fixture.write("\(second)/exercises/first-commands/\(script).sh", "set -euo pipefail\n")
        }
        try fixture.write("\(second)/exercises/first-commands/check.sh", "set -uo pipefail\n")
        #expect(fixture.issues().contains { $0.contains("prerequisite cycle") })
    }

    @Test func directivesMustMatchExercises() throws {
        let fixture = try ContentFixture()
        try fixture.write("\(fixture.lesson)/lesson.md", "# Meet the shell\n\n::exercise[other]\n")
        let issues = fixture.issues()
        #expect(issues.contains { $0.contains("exercise 'first-commands' must appear exactly once") })
        #expect(issues.contains { $0.contains("::exercise[other] has no matching exercise") })
    }

    @Test func titleMustMatchHeading() throws {
        let fixture = try ContentFixture()
        try fixture.write("\(fixture.lesson)/lesson.md", "# Something else\n\n::exercise[first-commands]\n")
        #expect(fixture.issues().contains { $0.contains("does not match manifest title") })
    }

    @Test func checksMustNotReadShellHistory() throws {
        let fixture = try ContentFixture()
        try fixture.write("\(fixture.lesson)/exercises/first-commands/check.sh", "set -uo pipefail\ngrep touch ~/.bash_history\n")
        #expect(fixture.issues().contains { $0.contains("judge state, not typed text") })
    }

    @Test func scriptsMustUseStrictMode() throws {
        let fixture = try ContentFixture()
        try fixture.write("\(fixture.lesson)/exercises/first-commands/solution.sh", "touch ~/hello.txt\n")
        #expect(fixture.issues().contains { $0.contains("must contain 'set -euo pipefail'") })
    }

    @Test func orphanedLessonFolders() throws {
        let fixture = try ContentFixture()
        try fixture.write("beginner/shell-basics/stray/lesson.md", "# Stray\n")
        #expect(fixture.issues() == ["beginner/shell-basics/stray: lesson folder is not listed in course.json"])
    }

    @Test func sourcesMustBeHTTPS() throws {
        let fixture = try ContentFixture()
        try fixture.write("\(fixture.lesson)/lesson.json", ContentFixture.lessonJSON(sourcesURL: "http://example.com"))
        #expect(fixture.issues().contains { $0.contains("sources[0] must use https") })
    }

    @Test func consoleBlocksNeedCommands() throws {
        let fixture = try ContentFixture()
        try fixture.write("\(fixture.lesson)/lesson.md", "# Meet the shell\n\n```console\njust output\n```\n\n::exercise[first-commands]\n")
        #expect(fixture.issues().contains { $0.contains("console block without any") })
    }

    @Test func plannedLessonsAreSkippedUnlessStrict() throws {
        let fixture = try ContentFixture()
        try fixture.write("course.json", ContentFixture.courseJSON(lessons: ["meet-the-shell", "not-written-yet"]))
        #expect(ContentValidator(root: fixture.root, strict: false).validate().isEmpty)
        #expect(ContentValidator(root: fixture.root, strict: true).validate().map(\.description)
                == ["beginner/shell-basics/not-written-yet/lesson.json: missing"])
        let course = try CourseLoader(root: fixture.root).load()
        #expect(course.module(id: "shell-basics")?.lessonIDs == ["shell-basics.meet-the-shell"])
        #expect(course.module(id: "shell-basics")?.plannedLessonCount == 2)
        #expect(throws: CourseLoadError.self) { try CourseLoader(root: fixture.root, strict: true).load() }
    }

    @Test func plannedModulesMayBeEmpty() throws {
        let fixture = try ContentFixture()
        try fixture.write("course.json", ContentFixture.courseJSON(lessons: ["meet-the-shell"], extraModule: true))
        #expect(fixture.issues() == [])
    }
}

/// Validates the real, shipped `Content/` folder.
struct ShippedContentTests {
    static let contentRoot = URL(filePath: #filePath)
        .deletingLastPathComponent()  // CourseKitTests
        .deletingLastPathComponent()  // Tests
        .deletingLastPathComponent()  // LinuxCourseKit
        .deletingLastPathComponent()  // Packages
        .deletingLastPathComponent()  // repository root
        .appending(path: "Content", directoryHint: .isDirectory)

    /// Strict: every lesson planned in course.json must exist and be valid.
    @Test func shippedContentIsValid() {
        let issues = ContentValidator(root: Self.contentRoot, strict: true).validate()
        #expect(issues.isEmpty, "\(issues.map(\.description).joined(separator: "\n"))")
    }

    @Test func shippedContentLoadsAndFollowsTheCurriculum() throws {
        let course = try CourseLoader(root: Self.contentRoot, strict: true).load()
        #expect(course.levels.map(\.level) == Level.allCases)
        #expect(course.modules.count == 29)
        #expect(course.modules.reduce(0) { $0 + $1.plannedLessonCount } == 148)
        #expect(course.orderedLessons.count == 148)
        let shellBasics = try #require(course.module(id: "shell-basics"))
        #expect(course.lessons(in: shellBasics).map(\.manifest.slug) ==
                ["meet-the-shell", "command-anatomy", "getting-help", "navigation", "working-faster"])
        #expect(course.lesson(after: "shell-basics.meet-the-shell")?.id == "shell-basics.command-anatomy")
    }
}
