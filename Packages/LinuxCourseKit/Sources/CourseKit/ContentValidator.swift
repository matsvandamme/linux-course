import Foundation

public struct ContentIssue: Sendable, Equatable, CustomStringConvertible {
    /// Path relative to the content root.
    public var file: String
    public var message: String

    public init(file: String, message: String) {
        self.file = file
        self.message = message
    }

    public var description: String { "\(file): \(message)" }
}

/// Exhaustive structural checks on `Content/` (ARCHITECTURE.md §13). Collects every issue it finds.
public struct ContentValidator: Sendable {
    public var root: URL
    /// Strict validation also requires every lesson listed in course.json to exist.
    public var strict: Bool

    public init(root: URL, strict: Bool = true) {
        self.root = root
        self.strict = strict
    }

    /// Patterns a check script must never contain: checks judge state, not typed text.
    static let forbiddenCheckPatterns = ["bash_history", "HISTFILE", "fc -l", "history "]

    public func validate() -> [ContentIssue] {
        var issues: [ContentIssue] = []
        let fileManager = FileManager.default

        let index: CourseIndex
        do {
            index = try CourseLoader(root: root).loadIndex()
        } catch {
            return [ContentIssue(file: "course.json", message: error.description)]
        }

        // Outline: every level exactly once, in order; unique module ids.
        if index.levels.map(\.id) != Level.allCases {
            issues.append(.init(file: "course.json", message: "levels must be \(Level.allCases.map(\.rawValue)) in that order"))
        }
        var moduleIDs = Set<String>()
        for module in index.levels.flatMap(\.modules) {
            if !ManifestParser.isValidSlug(module.id) {
                issues.append(.init(file: "course.json", message: "invalid module id '\(module.id)'"))
            }
            if !moduleIDs.insert(module.id).inserted {
                issues.append(.init(file: "course.json", message: "duplicate module id '\(module.id)'"))
            }
            if module.title.isEmpty || module.symbol.isEmpty || module.summary.isEmpty {
                issues.append(.init(file: "course.json", message: "module '\(module.id)' needs a title, symbol and summary"))
            }
            if Set(module.lessons).count != module.lessons.count {
                issues.append(.init(file: "course.json", message: "module '\(module.id)' lists a lesson twice"))
            }
        }

        // Lessons.
        var manifests: [String: (manifest: LessonManifest, file: String)] = [:]
        var referencedDirectories = Set<String>()
        let parser = ManifestParser()
        for level in index.levels {
            for module in level.modules {
                for slug in module.lessons {
                    let relative = "\(level.id.rawValue)/\(module.id)/\(slug)"
                    referencedDirectories.insert(relative)
                    let directory = CourseLoader.lessonDirectory(root: root, level: level.id, module: module.id, slug: slug)
                    if !strict && !fileManager.fileExists(atPath: directory.path) { continue }  // planned, not written yet
                    guard let data = fileManager.contents(atPath: directory.appending(path: "lesson.json").path) else {
                        issues.append(.init(file: "\(relative)/lesson.json", message: "missing"))
                        continue
                    }
                    let manifest: LessonManifest
                    do {
                        manifest = try parser.parse(data, file: "\(relative)/lesson.json",
                                                    expectation: .init(level: level.id, module: module.id, slug: slug))
                    } catch {
                        issues.append(.init(file: "\(relative)/lesson.json", message: "\(error.keyPath): \(error.reason)"))
                        continue
                    }
                    manifests[manifest.id] = (manifest, "\(relative)/lesson.json")
                    issues += validateLesson(manifest, directory: directory, relative: relative)
                }
            }
        }

        // Prerequisites exist and form no cycle.
        for (id, entry) in manifests {
            for prerequisite in entry.manifest.prerequisites where manifests[prerequisite] == nil {
                issues.append(.init(file: entry.file, message: "prerequisite '\(prerequisite)' of '\(id)' does not exist"))
            }
        }
        if let cycle = Self.findCycle(in: manifests.mapValues(\.manifest.prerequisites)) {
            issues.append(.init(file: "course.json", message: "prerequisite cycle: \(cycle.joined(separator: " → "))"))
        }

        // Orphaned lesson folders on disk.
        for level in Level.allCases {
            let levelURL = root.appending(path: level.rawValue, directoryHint: .isDirectory)
            guard let modules = try? fileManager.contentsOfDirectory(atPath: levelURL.path) else { continue }
            for module in modules where !module.hasPrefix(".") {
                let moduleURL = levelURL.appending(path: module, directoryHint: .isDirectory)
                guard let lessons = try? fileManager.contentsOfDirectory(atPath: moduleURL.path) else { continue }
                for lesson in lessons where !lesson.hasPrefix(".") {
                    let relative = "\(level.rawValue)/\(module)/\(lesson)"
                    if !referencedDirectories.contains(relative) {
                        issues.append(.init(file: relative, message: "lesson folder is not listed in course.json"))
                    }
                }
            }
        }
        return issues.sorted { ($0.file, $0.message) < ($1.file, $1.message) }
    }

    func validateLesson(_ manifest: LessonManifest, directory: URL, relative: String) -> [ContentIssue] {
        var issues: [ContentIssue] = []
        let fileManager = FileManager.default

        for (index, source) in manifest.sources.enumerated() {
            if let url = source.url, url.scheme != "https" {
                issues.append(.init(file: "\(relative)/lesson.json", message: "sources[\(index)] must use https"))
            }
        }

        // Markdown.
        let markdownURL = directory.appending(path: "lesson.md")
        guard let markdown = try? String(contentsOf: markdownURL, encoding: .utf8) else {
            issues.append(.init(file: "\(relative)/lesson.md", message: "missing"))
            return issues
        }
        let parsed = MarkdownBlockParser().parse(markdown)
        issues += parsed.issues.map { .init(file: "\(relative)/lesson.md", message: $0.description) }

        let h1s = parsed.blocks.compactMap { block -> String? in
            if case .heading(1, let text) = block { return text }
            return nil
        }
        if h1s.count != 1 {
            issues.append(.init(file: "\(relative)/lesson.md", message: "needs exactly one # heading, found \(h1s.count)"))
        } else if case .heading(1, let title) = parsed.blocks.first {
            if title != manifest.title {
                issues.append(.init(file: "\(relative)/lesson.md", message: "# heading '\(title)' does not match manifest title '\(manifest.title)'"))
            }
        } else {
            issues.append(.init(file: "\(relative)/lesson.md", message: "must start with the # heading"))
        }

        let directives = Self.allBlocks(parsed.blocks).compactMap { block -> String? in
            if case .exercise(let id) = block { return id }
            return nil
        }
        let exerciseIDs = manifest.exercises.map(\.id)
        for id in exerciseIDs where directives.filter({ $0 == id }).count != 1 {
            issues.append(.init(file: "\(relative)/lesson.md", message: "exercise '\(id)' must appear exactly once as ::exercise[\(id)]"))
        }
        for id in Set(directives) where !exerciseIDs.contains(id) {
            issues.append(.init(file: "\(relative)/lesson.md", message: "::exercise[\(id)] has no matching exercise in lesson.json"))
        }
        if exerciseIDs != directives.filter({ exerciseIDs.contains($0) }) {
            issues.append(.init(file: "\(relative)/lesson.md", message: "exercise directives must follow the manifest order"))
        }

        for case .code(let block) in Self.allBlocks(parsed.blocks) {
            if block.language == .console, block.transcript?.steps.isEmpty ?? true {
                issues.append(.init(file: "\(relative)/lesson.md", message: "console block without any `$ ` command"))
            }
            if let exit = block.attributes["exit"], Int(exit) == nil {
                issues.append(.init(file: "\(relative)/lesson.md", message: "exit=\(exit) is not a number"))
            }
            for key in block.attributes.keys where !["verify", "exit"].contains(key) {
                issues.append(.init(file: "\(relative)/lesson.md", message: "unknown code fence attribute '\(key)'"))
            }
        }

        // Scripts.
        func checkScript(_ path: String, label: String, strictMode: String) {
            let url = directory.appending(path: path)
            guard let text = try? String(contentsOf: url, encoding: .utf8) else {
                issues.append(.init(file: "\(relative)/\(path)", message: "\(label) script is missing"))
                return
            }
            if !text.contains(strictMode) {
                issues.append(.init(file: "\(relative)/\(path)", message: "\(label) script must contain '\(strictMode)'"))
            }
        }
        for exercise in manifest.exercises {
            if let setup = exercise.setup { checkScript(setup, label: "setup", strictMode: "set -euo pipefail") }
            checkScript(exercise.solution, label: "solution", strictMode: "set -euo pipefail")
            checkScript(exercise.check, label: "check", strictMode: "set -uo pipefail")
            if let text = try? String(contentsOf: directory.appending(path: exercise.check), encoding: .utf8) {
                for pattern in Self.forbiddenCheckPatterns where text.contains(pattern) {
                    issues.append(.init(file: "\(relative)/\(exercise.check)",
                                        message: "check scripts must judge state, not typed text (found '\(pattern)')"))
                }
            }
        }
        if fileManager.fileExists(atPath: directory.appending(path: "reset.sh").path) {
            checkScript("reset.sh", label: "reset", strictMode: "set -euo pipefail")
        }
        return issues
    }

    static func allBlocks(_ blocks: [MarkdownBlock]) -> [MarkdownBlock] {
        blocks.flatMap { block -> [MarkdownBlock] in
            switch block {
            case .quote(let inner), .callout(_, let inner): [block] + allBlocks(inner)
            default: [block]
            }
        }
    }

    /// Depth-first search for a cycle; returns the cycle's ids if one exists.
    static func findCycle(in graph: [String: [String]]) -> [String]? {
        var state: [String: Int] = [:]  // 1 = visiting, 2 = done
        var stack: [String] = []
        func visit(_ node: String) -> [String]? {
            if state[node] == 2 { return nil }
            if state[node] == 1 {
                let start = stack.firstIndex(of: node) ?? 0
                return Array(stack[start...]) + [node]
            }
            state[node] = 1
            stack.append(node)
            for next in graph[node] ?? [] where graph[next] != nil {
                if let cycle = visit(next) { return cycle }
            }
            stack.removeLast()
            state[node] = 2
            return nil
        }
        for node in graph.keys.sorted() {
            if let cycle = visit(node) { return cycle }
        }
        return nil
    }
}
