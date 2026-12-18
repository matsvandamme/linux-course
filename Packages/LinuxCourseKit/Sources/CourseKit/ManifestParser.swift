import Foundation

/// A manifest problem, located by file and JSON key path.
public struct ManifestError: Error, Sendable, Equatable, CustomStringConvertible {
    public enum Reason: Sendable, Equatable {
        case malformedJSON(String)
        case unsupportedSchemaVersion(Int)
        case idMismatch(expected: String, found: String)
        case levelMismatch(expected: Level, found: Level)
        case moduleMismatch(expected: String, found: String)
        case invalidIdentifier(String)
        case emptyTitle
        case estimatedMinutesOutOfRange(Int)
        case noExercises
        case duplicateExerciseID(String)
        case noHints(exercise: String)
        case emptyHint(exercise: String)
        case timeoutOutOfRange(exercise: String, seconds: Int)
        case scriptPathOutsideLesson(exercise: String, path: String)
        case capabilityNotPermitted(lab: LabKind, capability: Capability)
        case missingCapability(lab: LabKind)
        case noSources
        case sourceWithoutTitle(index: Int)
        case selfPrerequisite
    }

    public var file: String
    public var keyPath: String
    public var reason: Reason

    public var description: String { "\(file) [\(keyPath)]: \(reason)" }
}

/// Decodes `lesson.json` and applies the semantic rules from ARCHITECTURE.md §9.2.
public struct ManifestParser: Sendable {
    public init() {}

    /// Lesson and exercise ids: lowercase letters, digits and hyphens, starting with a letter.
    static func isValidSlug(_ s: some StringProtocol) -> Bool {
        guard let first = s.first, first.isLetter, first.isLowercase else { return false }
        return s.allSatisfy { ($0.isLetter && $0.isLowercase) || $0.isNumber || $0 == "-" }
            && !s.hasSuffix("-") && !s.contains("--")
    }

    /// Parses a manifest. `expectation` carries what the manifest's location in `course.json` implies.
    public func parse(
        _ data: Data,
        file: String = "lesson.json",
        expectation: Expectation? = nil
    ) throws(ManifestError) -> LessonManifest {
        func fail(_ keyPath: String, _ reason: ManifestError.Reason) -> ManifestError {
            ManifestError(file: file, keyPath: keyPath, reason: reason)
        }

        let manifest: LessonManifest
        do {
            let decoder = JSONDecoder()
            manifest = try decoder.decode(LessonManifest.self, from: data)
        } catch let error as DecodingError {
            throw fail(Self.keyPath(of: error), .malformedJSON(Self.summary(of: error)))
        } catch {
            throw fail("", .malformedJSON(error.localizedDescription))
        }

        guard manifest.schemaVersion == LessonManifest.supportedSchemaVersion else {
            throw fail("schemaVersion", .unsupportedSchemaVersion(manifest.schemaVersion))
        }

        let parts = manifest.id.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 2, parts.allSatisfy(Self.isValidSlug) else {
            throw fail("id", .invalidIdentifier(manifest.id))
        }
        if let expectation {
            let expectedID = "\(expectation.module).\(expectation.slug)"
            guard manifest.id == expectedID else {
                throw fail("id", .idMismatch(expected: expectedID, found: manifest.id))
            }
            guard manifest.level == expectation.level else {
                throw fail("level", .levelMismatch(expected: expectation.level, found: manifest.level))
            }
        }
        guard String(parts[0]) == manifest.module else {
            throw fail("module", .moduleMismatch(expected: String(parts[0]), found: manifest.module))
        }
        guard !manifest.title.trimmingCharacters(in: .whitespaces).isEmpty else {
            throw fail("title", .emptyTitle)
        }
        guard (1...120).contains(manifest.estimatedMinutes) else {
            throw fail("estimatedMinutes", .estimatedMinutesOutOfRange(manifest.estimatedMinutes))
        }
        guard !manifest.prerequisites.contains(manifest.id) else {
            throw fail("prerequisites", .selfPrerequisite)
        }
        for (index, prerequisite) in manifest.prerequisites.enumerated() {
            let p = prerequisite.split(separator: ".", omittingEmptySubsequences: false)
            guard p.count == 2, p.allSatisfy(Self.isValidSlug) else {
                throw fail("prerequisites[\(index)]", .invalidIdentifier(prerequisite))
            }
        }

        let environment = manifest.environment
        for capability in environment.capabilities
        where !environment.lab.permittedCapabilities.contains(capability) {
            throw fail("environment.capabilities", .capabilityNotPermitted(lab: environment.lab, capability: capability))
        }
        if !environment.lab.permittedCapabilities.isEmpty,
           Set(environment.capabilities) != environment.lab.permittedCapabilities {
            throw fail("environment.capabilities", .missingCapability(lab: environment.lab))
        }

        guard !manifest.sources.isEmpty else { throw fail("sources", .noSources) }
        for (index, source) in manifest.sources.enumerated()
        where source.title.trimmingCharacters(in: .whitespaces).isEmpty {
            throw fail("sources[\(index)].title", .sourceWithoutTitle(index: index))
        }

        guard !manifest.exercises.isEmpty else { throw fail("exercises", .noExercises) }
        var seen = Set<String>()
        for (index, exercise) in manifest.exercises.enumerated() {
            let path = "exercises[\(index)]"
            guard Self.isValidSlug(exercise.id) else {
                throw fail("\(path).id", .invalidIdentifier(exercise.id))
            }
            guard seen.insert(exercise.id).inserted else {
                throw fail("\(path).id", .duplicateExerciseID(exercise.id))
            }
            guard !exercise.title.trimmingCharacters(in: .whitespaces).isEmpty else {
                throw fail("\(path).title", .emptyTitle)
            }
            guard !exercise.hints.isEmpty else { throw fail("\(path).hints", .noHints(exercise: exercise.id)) }
            if exercise.hints.contains(where: { $0.trimmingCharacters(in: .whitespaces).isEmpty }) {
                throw fail("\(path).hints", .emptyHint(exercise: exercise.id))
            }
            guard (1...120).contains(exercise.timeoutSeconds) else {
                throw fail("\(path).timeoutSeconds", .timeoutOutOfRange(exercise: exercise.id, seconds: exercise.timeoutSeconds))
            }
            for (key, script) in [("setup", exercise.setup), ("solution", exercise.solution), ("check", exercise.check)] {
                guard let script else { continue }
                guard Self.isContainedRelativePath(script) else {
                    throw fail("\(path).\(key)", .scriptPathOutsideLesson(exercise: exercise.id, path: script))
                }
            }
        }
        return manifest
    }

    /// What a manifest must agree with, derived from its position in `course.json`.
    public struct Expectation: Sendable, Equatable {
        public var level: Level
        public var module: String
        public var slug: String

        public init(level: Level, module: String, slug: String) {
            self.level = level
            self.module = module
            self.slug = slug
        }
    }

    static func isContainedRelativePath(_ path: String) -> Bool {
        !path.isEmpty && !path.hasPrefix("/") && !path.split(separator: "/").contains("..")
    }

    static func keyPath(of error: DecodingError) -> String {
        let context: DecodingError.Context? = switch error {
        case .typeMismatch(_, let c), .valueNotFound(_, let c), .keyNotFound(_, let c), .dataCorrupted(let c): c
        @unknown default: nil
        }
        var components = context?.codingPath.map { $0.intValue.map { "[\($0)]" } ?? ".\($0.stringValue)" } ?? []
        if case .keyNotFound(let key, _) = error { components.append(".\(key.stringValue)") }
        let joined = components.joined()
        return joined.hasPrefix(".") ? String(joined.dropFirst()) : joined
    }

    static func summary(of error: DecodingError) -> String {
        switch error {
        case .keyNotFound(let key, _): "missing key '\(key.stringValue)'"
        case .typeMismatch(let type, _): "expected \(type)"
        case .valueNotFound(let type, _): "missing value of type \(type)"
        case .dataCorrupted(let context): context.debugDescription
        @unknown default: "\(error)"
        }
    }
}
