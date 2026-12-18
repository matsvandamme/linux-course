import CryptoKit
import Foundation

/// The course image tag: the first 12 hex characters of a SHA-256 over every file in the build
/// context (relative path, NUL, contents), in sorted path order. Any change to `Docker/` changes it.
public enum ImageVersion {
    public static func compute(contextDirectory: URL) throws -> String {
        let root = contextDirectory.standardizedFileURL.resolvingSymlinksInPath()
        guard let enumerator = FileManager.default.enumerator(
            at: root, includingPropertiesForKeys: [.isRegularFileKey], options: []
        ) else { throw CocoaError(.fileReadNoSuchFile) }

        var files: [(String, URL)] = []
        for case let url as URL in enumerator {
            guard try url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true else { continue }
            let relative = url.standardizedFileURL.resolvingSymlinksInPath().path.dropFirst(root.path.count + 1)
            if relative.hasSuffix(".DS_Store") { continue }
            files.append((String(relative), url))
        }
        var hasher = SHA256()
        for (relative, url) in files.sorted(by: { $0.0 < $1.0 }) {
            hasher.update(data: Data(relative.utf8))
            hasher.update(data: Data([0]))
            hasher.update(data: try Data(contentsOf: url))
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined().prefix(12).description
    }
}
