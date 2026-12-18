import ContainerKit
import CourseKit
import Foundation

/// verify-content: validates the course and proves every exercise in a real container
/// (docs/ARCHITECTURE.md §13). Run through scripts/verify-content.sh from the repository root.

struct Options {
    var content = URL(filePath: "Content", directoryHint: .isDirectory)
    var dockerContext = URL(filePath: "Docker", directoryHint: .isDirectory)
    var validateOnly = false
    var lesson: String?
    var module: String?
    var level: Level?
    var allowLabs = false
    var strict = false

    static let usage = """
        usage: verify-content [--validate-only] [--lesson <id>] [--module <id>] [--level <level>]
                              [--allow-labs] [--strict] [--content <dir>] [--docker <dir>]
          --validate-only  structural checks only; no Docker needed
          --allow-labs     also verify lessons whose lab adds Linux capabilities
          --strict         every lesson planned in course.json must be written
        """

    init(arguments: [String]) throws {
        var iterator = arguments.dropFirst().makeIterator()
        while let argument = iterator.next() {
            switch argument {
            case "--validate-only": validateOnly = true
            case "--allow-labs": allowLabs = true
            case "--lesson": lesson = iterator.next()
            case "--module": module = iterator.next()
            case "--strict": strict = true
            case "--level":
                guard let value = iterator.next(), let parsed = Level(rawValue: value) else { throw UsageError() }
                level = parsed
            case "--content": content = URL(filePath: iterator.next() ?? "", directoryHint: .isDirectory)
            case "--docker": dockerContext = URL(filePath: iterator.next() ?? "", directoryHint: .isDirectory)
            case "-h", "--help": throw UsageError()
            default: throw UsageError()
            }
        }
    }

    struct UsageError: Error {}
}

struct Row {
    var lesson: String
    var item: String
    var negative = "—"
    var positive = "—"
    var afterReset = "—"
    var note = ""
    var failed = false
}

func line(_ text: String) {
    FileHandle.standardOutput.write(Data((text + "\n").utf8))
}

@main
struct VerifyContent {
    static func main() async {
        let options: Options
        do {
            options = try Options(arguments: CommandLine.arguments)
        } catch {
            line(Options.usage)
            exit(64)
        }
        exit(await run(options))
    }

    static func run(_ options: Options) async -> Int32 {
        // 1. Structure. With a filter, only issues inside the selected lessons (or course.json)
        //    count, so one author's draft can't fail another author's run.
        let filtered = options.lesson != nil || options.module != nil || options.level != nil
        var issues = ContentValidator(root: options.content, strict: options.strict).validate()
        if filtered {
            let prefixes = selectedPrefixes(options)
            issues = issues.filter { issue in issue.file == "course.json" || prefixes.contains { issue.file.hasPrefix($0) } }
        }
        if !issues.isEmpty {
            line("Content validation failed with \(issues.count) issue(s):")
            issues.forEach { line("  ✘ \($0)") }
            return 1
        }
        let course: Course
        do {
            course = try CourseLoader(root: options.content, strict: options.strict).load()
        } catch {
            line("✘ \(error)")
            return 1
        }
        var lessons = course.orderedLessons
        if let level = options.level { lessons = lessons.filter { $0.level == level } }
        if let module = options.module { lessons = lessons.filter { $0.moduleID == module } }
        if let id = options.lesson { lessons = lessons.filter { $0.id == id } }
        if filtered && lessons.isEmpty {
            line("✘ No written lessons match the filter.")
            return 1
        }
        let exerciseCount = lessons.reduce(0) { $0 + $1.exercises.count }
        line("✔ Content valid: \(lessons.count) lesson(s), \(exerciseCount) exercise(s).")
        if options.validateOnly { return 0 }

        // 2. Engine and image.
        let version: String
        do {
            version = try ImageVersion.compute(contextDirectory: options.dockerContext)
        } catch {
            line("✘ Cannot read the Docker build context at \(options.dockerContext.path): \(error)")
            return 1
        }
        let configuration = CourseContainerConfiguration(imageVersion: version, buildContext: options.dockerContext.absoluteURL)
        let service = ContainerService(runner: FoundationProcessRunner(), configuration: configuration)
        guard case .ready(let engineVersion, let docker) = await service.engineStatus() else {
            line("✘ Docker engine unavailable: \(await service.engineStatus())")
            return 2
        }
        line("✔ Docker \(engineVersion) at \(docker.path)")
        do {
            if try await service.imageStatus() != .ready {
                line("… Building \(configuration.imageReference)")
                var lastStep = -1
                for try await progress in service.buildImage() where progress.step != lastStep {
                    lastStep = progress.step
                    line("  [\(progress.step)/\(progress.totalSteps)] \(progress.message)")
                }
            }
            line("✔ Image \(configuration.imageReference)")
        } catch {
            line("✘ \(error)")
            return 1
        }

        // 3. Lessons. Every resource of this run carries the run's label.
        let runID = String(UUID().uuidString.prefix(8)).lowercased()
        var rows: [Row] = []
        for lesson in lessons {
            rows += await verify(lesson, service: service, allowLabs: options.allowLabs, runID: runID)
            try? await service.removeScratchContainers(runID: runID)
        }

        // 4. Report.
        line("")
        line(pad("Lesson", 36) + pad("Exercise / block", 28) + pad("Fresh→fail", 12) + pad("Solved→pass", 13) + pad("Reset→fail", 12) + "Note")
        for row in rows {
            line(pad(row.lesson, 36) + pad(row.item, 28) + pad(row.negative, 12) + pad(row.positive, 13) + pad(row.afterReset, 12) + row.note)
        }
        let failures = rows.filter(\.failed).count
        line("")
        line(failures == 0 ? "✔ verify-content: 0 failures" : "✘ verify-content: \(failures) failure(s)")
        return failures == 0 ? 0 : 1
    }

    static func pad(_ text: String, _ width: Int) -> String {
        text.count >= width ? String(text.prefix(width - 1)) + " " : text + String(repeating: " ", count: width - text.count)
    }

    static func selectedPrefixes(_ options: Options) -> [String] {
        guard let index = try? CourseLoader(root: options.content).loadIndex() else { return [] }
        var prefixes: [String] = []
        for level in index.levels where options.level == nil || options.level == level.id {
            for module in level.modules where options.module == nil || options.module == module.id {
                for slug in module.lessons where options.lesson == nil || options.lesson == "\(module.id).\(slug)" {
                    prefixes.append("\(level.id.rawValue)/\(module.id)/\(slug)")
                }
            }
        }
        return prefixes
    }

    static func verify(_ lesson: Lesson, service: ContainerService, allowLabs: Bool, runID: String) async -> [Row] {
        let lab = lesson.manifest.environment.lab
        if !lab.permittedCapabilities.isEmpty && !allowLabs {
            return [Row(lesson: lesson.id, item: "(all)", note: "skipped: lab adds \(lab.permittedCapabilities.map(\.rawValue).sorted()); rerun with --allow-labs once approved", failed: true)]
        }
        var rows: [Row] = []
        let slug = lesson.manifest.slug

        // a. Every console command runs, with the expected exit status and (if marked) output.
        let blocks = MarkdownBlockParser().parse(lesson.markdown).blocks.flatMap(flatten).compactMap { block -> CodeBlock? in
            if case .code(let code) = block, code.language == .console { return code }
            return nil
        }
        if !blocks.isEmpty {
            do {
                let container = try await service.createScratchContainer(lab: lab, suffix: "\(runID)-\(slug)-commands", runID: runID)
                try await service.prepareStartingState(lesson, in: container)
                for (index, block) in blocks.enumerated() {
                    let results = try await service.verifyConsoleBlock(block, in: container)
                    let failing = results.filter { !$0.passed }
                    var row = Row(lesson: lesson.id, item: "console block \(index + 1)")
                    row.positive = failing.isEmpty ? "✔ runs" : "✘"
                    if let first = failing.first {
                        row.failed = true
                        row.note = "`\(first.command)` exit \(first.actualExitStatus.map(String.init) ?? "?") (want \(first.expectedExitStatus))"
                            + (first.comparesOutput ? "; output was: \(first.actualOutput.replacingOccurrences(of: "\n", with: "⏎"))" : "")
                    }
                    rows.append(row)
                }
            } catch {
                rows.append(Row(lesson: lesson.id, item: "console blocks", note: "error: \(error)", failed: true))
            }
            try? await service.removeScratchContainers(runID: runID)
        }

        // b. Each check fails on a fresh container that only has that exercise's setup.
        var exerciseRows: [String: Row] = [:]
        for exercise in lesson.exercises {
            var row = Row(lesson: lesson.id, item: exercise.id)
            do {
                let container = try await service.createScratchContainer(lab: lab, suffix: "\(runID)-\(slug)-\(exercise.id)-fresh", runID: runID)
                try await service.prepareStartingState(lesson, in: container, exercises: [exercise])
                let result = await service.runCheck(exercise, lesson: lesson, in: container)
                row.negative = result.outcome == .failed ? "✔ fails" : "✘ \(result.outcome)"
                if result.outcome != .failed { row.failed = true; row.note = "fresh check: \(result.message)" }
            } catch {
                row.negative = "✘ error"
                row.failed = true
                row.note = "\(error)"
            }
            exerciseRows[exercise.id] = row
            try? await service.removeScratchContainers(runID: runID)
        }

        // c. Solutions make checks pass; Reset Lesson makes them fail again.
        do {
            let container = try await service.createScratchContainer(lab: lab, suffix: "\(runID)-\(slug)-solved", runID: runID)
            try await service.prepareStartingState(lesson, in: container)
            for exercise in lesson.exercises {
                var row = exerciseRows[exercise.id]!
                let solution = try await service.runSolution(exercise, lesson: lesson, in: container)
                if !solution.succeeded {
                    row.positive = "✘ solution"
                    row.failed = true
                    row.note += " solution exit \(solution.exitCode): \(solution.stderr.prefix(200))"
                } else {
                    let result = await service.runCheck(exercise, lesson: lesson, in: container)
                    row.positive = result.outcome == .passed ? "✔ passes" : "✘ \(result.outcome)"
                    if result.outcome != .passed { row.failed = true; row.note += " solved check: \(result.message)" }
                }
                exerciseRows[exercise.id] = row
            }
            try await service.resetLesson(lesson, in: container)
            for exercise in lesson.exercises {
                var row = exerciseRows[exercise.id]!
                let result = await service.runCheck(exercise, lesson: lesson, in: container)
                row.afterReset = result.outcome == .failed ? "✔ fails" : "✘ \(result.outcome)"
                if result.outcome != .failed { row.failed = true; row.note += " after reset: \(result.message)" }
                exerciseRows[exercise.id] = row
            }
        } catch {
            for exercise in lesson.exercises {
                exerciseRows[exercise.id]?.failed = true
                exerciseRows[exercise.id]?.note += " error: \(error)"
            }
        }
        return rows + lesson.exercises.compactMap { exerciseRows[$0.id] }
    }

    static func flatten(_ block: MarkdownBlock) -> [MarkdownBlock] {
        switch block {
        case .quote(let inner), .callout(_, let inner): [block] + inner.flatMap(flatten)
        default: [block]
        }
    }
}
