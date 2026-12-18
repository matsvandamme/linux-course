import Foundation
import Testing
@testable import CourseKit

struct ManifestParserTests {
    static func manifestJSON(_ mutate: (inout [String: Any]) -> Void = { _ in }) -> Data {
        var object: [String: Any] = [
            "schemaVersion": 1,
            "id": "shell-basics.meet-the-shell",
            "title": "Meet the shell",
            "level": "beginner",
            "module": "shell-basics",
            "prerequisites": [String](),
            "estimatedMinutes": 10,
            "environment": ["lab": "standard", "capabilities": [String]()],
            "sources": [["title": "bash(1)", "url": "https://manpages.ubuntu.com/manpages/noble/man1/bash.1.html"]],
            "exercises": [[
                "id": "first-commands",
                "title": "Leave a note",
                "prompt": "Create `hello.txt`.",
                "hints": ["Use touch."],
                "setup": "exercises/first-commands/setup.sh",
                "solution": "exercises/first-commands/solution.sh",
                "check": "exercises/first-commands/check.sh",
                "timeoutSeconds": 10,
            ]],
        ]
        mutate(&object)
        return try! JSONSerialization.data(withJSONObject: object)
    }

    static func exercise(_ mutate: @escaping (inout [String: Any]) -> Void) -> (inout [String: Any]) -> Void {
        { object in
            var exercises = object["exercises"] as! [[String: Any]]
            mutate(&exercises[0])
            object["exercises"] = exercises
        }
    }

    let expectation = ManifestParser.Expectation(level: .beginner, module: "shell-basics", slug: "meet-the-shell")

    func reason(_ data: Data, expectation: ManifestParser.Expectation? = nil) -> ManifestError.Reason? {
        do {
            _ = try ManifestParser().parse(data, expectation: expectation)
            return nil
        } catch {
            return error.reason
        }
    }

    @Test func parsesAValidManifest() throws {
        let manifest = try ManifestParser().parse(Self.manifestJSON(), expectation: expectation)
        #expect(manifest.id == "shell-basics.meet-the-shell")
        #expect(manifest.slug == "meet-the-shell")
        #expect(manifest.level == .beginner)
        #expect(manifest.environment == .standard)
        #expect(manifest.exercises.first?.hints == ["Use touch."])
        #expect(manifest.sources.first?.url?.host() == "manpages.ubuntu.com")
    }

    @Test func reportsMissingKeysWithTheirPath() {
        let data = Self.manifestJSON { $0.removeValue(forKey: "title") }
        do {
            _ = try ManifestParser().parse(data, file: "x/lesson.json")
            Issue.record("expected an error")
        } catch {
            #expect(error.file == "x/lesson.json")
            #expect(error.keyPath == "title")
            guard case .malformedJSON = error.reason else { Issue.record("wrong reason \(error.reason)"); return }
        }
    }

    @Test func rejectsNonJSON() {
        guard case .malformedJSON = reason(Data("not json".utf8)) else { Issue.record("expected malformedJSON"); return }
    }

    @Test func rejectsUnknownLevel() {
        guard case .malformedJSON = reason(Self.manifestJSON { $0["level"] = "guru" }) else {
            Issue.record("expected malformedJSON"); return
        }
    }

    @Test func rejectsUnsupportedSchemaVersion() {
        #expect(reason(Self.manifestJSON { $0["schemaVersion"] = 2 }) == .unsupportedSchemaVersion(2))
    }

    @Test(arguments: ["Shell.basics", "shell-basics", "shell-basics.", "shell-basics.Meet", "shell--basics.x", "a.b.c"])
    func rejectsInvalidIdentifiers(id: String) {
        #expect(reason(Self.manifestJSON { $0["id"] = id }) == .invalidIdentifier(id))
    }

    @Test func idMustMatchItsFolder() {
        let data = Self.manifestJSON { $0["id"] = "shell-basics.other" }
        #expect(reason(data, expectation: expectation) == .idMismatch(expected: "shell-basics.meet-the-shell", found: "shell-basics.other"))
    }

    @Test func levelMustMatchItsFolder() {
        let data = Self.manifestJSON { $0["level"] = "expert" }
        #expect(reason(data, expectation: expectation) == .levelMismatch(expected: .beginner, found: .expert))
    }

    @Test func moduleMustMatchTheIdPrefix() {
        #expect(reason(Self.manifestJSON { $0["module"] = "filesystem" }) == .moduleMismatch(expected: "shell-basics", found: "filesystem"))
    }

    @Test func rejectsEmptyTitle() {
        #expect(reason(Self.manifestJSON { $0["title"] = "  " }) == .emptyTitle)
    }

    @Test(arguments: [0, 121, -5])
    func rejectsUnreasonableDuration(minutes: Int) {
        #expect(reason(Self.manifestJSON { $0["estimatedMinutes"] = minutes }) == .estimatedMinutesOutOfRange(minutes))
    }

    @Test func rejectsSelfPrerequisite() {
        #expect(reason(Self.manifestJSON { $0["prerequisites"] = ["shell-basics.meet-the-shell"] }) == .selfPrerequisite)
    }

    @Test func rejectsMalformedPrerequisite() {
        #expect(reason(Self.manifestJSON { $0["prerequisites"] = ["nope"] }) == .invalidIdentifier("nope"))
    }

    @Test func requiresAtLeastOneExercise() {
        #expect(reason(Self.manifestJSON { $0["exercises"] = [[String: Any]]() }) == .noExercises)
    }

    @Test func rejectsDuplicateExerciseIDs() {
        let data = Self.manifestJSON { object in
            let exercises = object["exercises"] as! [[String: Any]]
            object["exercises"] = exercises + exercises
        }
        #expect(reason(data) == .duplicateExerciseID("first-commands"))
    }

    @Test func requiresHints() {
        #expect(reason(Self.manifestJSON(Self.exercise { $0["hints"] = [String]() })) == .noHints(exercise: "first-commands"))
        #expect(reason(Self.manifestJSON(Self.exercise { $0["hints"] = ["ok", " "] })) == .emptyHint(exercise: "first-commands"))
    }

    @Test(arguments: [0, 121])
    func rejectsUnreasonableTimeouts(seconds: Int) {
        #expect(reason(Self.manifestJSON(Self.exercise { $0["timeoutSeconds"] = seconds }))
                == .timeoutOutOfRange(exercise: "first-commands", seconds: seconds))
    }

    @Test(arguments: ["/etc/passwd", "../other/check.sh", "exercises/../../x.sh"])
    func scriptsMustStayInsideTheLesson(path: String) {
        #expect(reason(Self.manifestJSON(Self.exercise { $0["check"] = path }))
                == .scriptPathOutsideLesson(exercise: "first-commands", path: path))
    }

    @Test func standardLabCannotRequestCapabilities() {
        let data = Self.manifestJSON { $0["environment"] = ["lab": "standard", "capabilities": ["NET_ADMIN"]] }
        #expect(reason(data) == .capabilityNotPermitted(lab: .standard, capability: .netAdmin))
    }

    @Test func capabilityLabsMustDeclareTheirCapability() {
        let missing = Self.manifestJSON { $0["environment"] = ["lab": "net-admin", "capabilities": [String]()] }
        #expect(reason(missing) == .missingCapability(lab: .netAdmin))
        let wrong = Self.manifestJSON { $0["environment"] = ["lab": "net-admin", "capabilities": ["SYS_ADMIN"]] }
        #expect(reason(wrong) == .capabilityNotPermitted(lab: .netAdmin, capability: .sysAdmin))
        let ok = Self.manifestJSON { $0["environment"] = ["lab": "net-admin", "capabilities": ["NET_ADMIN"]] }
        #expect(reason(ok) == nil)
    }

    @Test func unknownCapabilitiesAreRejectedByDecoding() {
        let data = Self.manifestJSON { $0["environment"] = ["lab": "sys-admin", "capabilities": ["SYS_MODULE"]] }
        guard case .malformedJSON = reason(data) else { Issue.record("expected malformedJSON"); return }
    }

    @Test func requiresSources() {
        #expect(reason(Self.manifestJSON { $0["sources"] = [[String: Any]]() }) == .noSources)
        #expect(reason(Self.manifestJSON { $0["sources"] = [["title": ""]] }) == .sourceWithoutTitle(index: 0))
    }

    @Test func setupIsOptional() throws {
        let data = Self.manifestJSON(Self.exercise { $0.removeValue(forKey: "setup") })
        let manifest = try ManifestParser().parse(data)
        #expect(manifest.exercises[0].setup == nil)
    }
}
