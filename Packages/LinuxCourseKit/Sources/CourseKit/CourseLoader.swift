import Foundation

public enum CourseLoadError: Error, Sendable, CustomStringConvertible {
    case missingFile(String)
    case invalidCourseIndex(String)
    case invalidManifest(ManifestError)

    public var description: String {
        switch self {
        case .missingFile(let path): "missing file \(path)"
        case .invalidCourseIndex(let reason): "course.json: \(reason)"
        case .invalidManifest(let error): error.description
        }
    }
}

/// Loads `Content/` into a `Course`. Fails on the first problem; `ContentValidator` reports all of them.
public struct CourseLoader: Sendable {
    public var root: URL
    /// When false, lessons listed in course.json whose folder doesn't exist yet are "planned"
    /// and skipped. Strict loading treats them as missing files.
    public var strict: Bool

    public init(root: URL, strict: Bool = false) {
        self.root = root
        self.strict = strict
    }

    public static func lessonDirectory(root: URL, level: Level, module: String, slug: String) -> URL {
        root.appending(path: level.rawValue, directoryHint: .isDirectory)
            .appending(path: module, directoryHint: .isDirectory)
            .appending(path: slug, directoryHint: .isDirectory)
    }

    public func loadIndex() throws(CourseLoadError) -> CourseIndex {
        let url = root.appending(path: "course.json")
        guard let data = try? Data(contentsOf: url) else { throw .missingFile("course.json") }
        do {
            let index = try JSONDecoder().decode(CourseIndex.self, from: data)
            guard index.schemaVersion == CourseIndex.supportedSchemaVersion else {
                throw CourseLoadError.invalidCourseIndex("unsupported schemaVersion \(index.schemaVersion)")
            }
            return index
        } catch let error as CourseLoadError {
            throw error
        } catch {
            throw .invalidCourseIndex(String(describing: error))
        }
    }

    func loadLesson(directory: URL, relative: String, expectation: ManifestParser.Expectation) throws(CourseLoadError) -> Lesson {
        guard let manifestData = try? Data(contentsOf: directory.appending(path: "lesson.json")) else {
            throw .missingFile("\(relative)/lesson.json")
        }
        let manifest: LessonManifest
        do {
            manifest = try ManifestParser().parse(manifestData, file: "\(relative)/lesson.json", expectation: expectation)
        } catch {
            throw .invalidManifest(error)
        }
        guard let markdown = try? String(contentsOf: directory.appending(path: "lesson.md"), encoding: .utf8) else {
            throw .missingFile("\(relative)/lesson.md")
        }
        return Lesson(manifest: manifest, directory: directory, markdown: markdown)
    }

    public func load() throws(CourseLoadError) -> Course {
        let index = try loadIndex()
        let parser = ManifestParser()
        var levels: [CourseLevel] = []
        var lessons: [Lesson] = []
        for levelEntry in index.levels {
            var modules: [CourseModule] = []
            for module in levelEntry.modules {
                var ids: [String] = []
                for slug in module.lessons {
                    let directory = Self.lessonDirectory(root: root, level: levelEntry.id, module: module.id, slug: slug)
                    let relative = "\(levelEntry.id.rawValue)/\(module.id)/\(slug)"
                    if !strict && !FileManager.default.fileExists(atPath: directory.path) { continue }
                    if !strict {
                        // While a course is being authored, a lesson that doesn't load yet is skipped
                        // (ContentValidator reports why) rather than taking the whole course down.
                        guard let lesson = try? loadLesson(directory: directory, relative: relative,
                                                           expectation: .init(level: levelEntry.id, module: module.id, slug: slug)) else { continue }
                        lessons.append(lesson)
                        ids.append(lesson.id)
                        continue
                    }
                    guard let manifestData = try? Data(contentsOf: directory.appending(path: "lesson.json")) else {
                        throw .missingFile("\(relative)/lesson.json")
                    }
                    let manifest: LessonManifest
                    do {
                        manifest = try parser.parse(
                            manifestData,
                            file: "\(relative)/lesson.json",
                            expectation: .init(level: levelEntry.id, module: module.id, slug: slug)
                        )
                    } catch {
                        throw .invalidManifest(error)
                    }
                    guard let markdown = try? String(contentsOf: directory.appending(path: "lesson.md"), encoding: .utf8) else {
                        throw .missingFile("\(relative)/lesson.md")
                    }
                    lessons.append(Lesson(manifest: manifest, directory: directory, markdown: markdown))
                    ids.append(manifest.id)
                }
                modules.append(CourseModule(
                    id: module.id, level: levelEntry.id, title: module.title,
                    symbol: module.symbol, summary: module.summary, lessonIDs: ids,
                    plannedLessonCount: module.lessons.count
                ))
            }
            levels.append(CourseLevel(level: levelEntry.id, modules: modules))
        }
        return Course(levels: levels, lessons: lessons)
    }
}
