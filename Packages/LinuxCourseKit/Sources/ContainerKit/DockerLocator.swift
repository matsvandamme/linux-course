import Foundation

/// Finds the `docker` CLI at well-known locations (ARCHITECTURE.md §5). `PATH` is never consulted,
/// because apps launched from Finder inherit a minimal `PATH`.
public struct DockerLocator: Sendable {
    public var candidates: [URL]
    private let isExecutable: @Sendable (URL) -> Bool

    public init(
        homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser,
        isExecutable: @escaping @Sendable (URL) -> Bool = DockerLocator.isExecutableFile
    ) {
        self.candidates = Self.candidatePaths(homeDirectory: homeDirectory)
        self.isExecutable = isExecutable
    }

    public static func candidatePaths(homeDirectory: URL) -> [URL] {
        [
            URL(filePath: "/usr/local/bin/docker"),
            URL(filePath: "/opt/homebrew/bin/docker"),
            URL(filePath: "/Applications/Docker.app/Contents/Resources/bin/docker"),
            homeDirectory.appending(path: ".docker/bin/docker"),
            homeDirectory.appending(path: ".orbstack/bin/docker"),
        ]
    }

    /// The first candidate that is an executable regular file (symlinks resolved).
    public func locate() -> URL? {
        candidates.first(where: isExecutable)
    }

    public static let isExecutableFile: @Sendable (URL) -> Bool = { url in
        let resolved = url.resolvingSymlinksInPath()
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: resolved.path, isDirectory: &isDirectory), !isDirectory.boolValue else {
            return false
        }
        return FileManager.default.isExecutableFile(atPath: resolved.path)
    }

    /// The environment given to every `docker` child process. The docker binary's own directory comes
    /// first so credential helpers such as `docker-credential-desktop` are found.
    public static func environment(for docker: URL, inheriting parent: [String: String]) -> [String: String] {
        var environment: [String: String] = [
            "PATH": ([docker.deletingLastPathComponent().path] + ["/usr/local/bin", "/opt/homebrew/bin", "/usr/bin", "/bin", "/usr/sbin", "/sbin"])
                .reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
                .joined(separator: ":"),
            "LANG": "C.UTF-8",
            "DOCKER_CLI_HINTS": "false",
        ]
        for key in ["HOME", "USER", "LOGNAME", "TMPDIR"] {
            if let value = parent[key] { environment[key] = value }
        }
        // User-chosen engine settings pass through unchanged; the app never edits them.
        for (key, value) in parent where key.hasPrefix("DOCKER_") && key != "DOCKER_CLI_HINTS" {
            environment[key] = value
        }
        return environment
    }
}
