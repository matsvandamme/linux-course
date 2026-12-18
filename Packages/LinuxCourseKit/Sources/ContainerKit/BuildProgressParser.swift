import Foundation

/// Turns `docker build --progress=plain` output into monotonic progress.
/// Step lines look like `#7 [4/12] RUN apt-get update`; stage-prefixed ones like `#9 [build 2/3] …`.
public struct BuildProgressParser: Sendable {
    public private(set) var current = BuildProgress(step: 0, totalSteps: 0, message: "Preparing…", logLine: "")

    public init() {}

    public mutating func consume(_ line: String) -> BuildProgress {
        current.logLine = line
        if let (step, total, message) = Self.parseStep(line) {
            // Multi-stage builds report each stage's own count; only ever move forward.
            if total >= current.totalSteps {
                if total > current.totalSteps || step > current.step {
                    current.step = step
                    current.totalSteps = total
                }
                current.message = message
            }
        }
        return current
    }

    static func parseStep(_ line: String) -> (Int, Int, String)? {
        guard line.hasPrefix("#"), let open = line.firstIndex(of: "["), let close = line[open...].firstIndex(of: "]") else {
            return nil
        }
        let inside = line[line.index(after: open)..<close]
        let fraction = inside.split(separator: " ").last ?? inside[...]
        let parts = fraction.split(separator: "/")
        guard parts.count == 2, let step = Int(parts[0]), let total = Int(parts[1]), total > 0 else { return nil }
        let message = line[line.index(after: close)...].trimmingCharacters(in: .whitespaces)
        return (step, total, Self.friendly(message))
    }

    /// A short human description of a Dockerfile instruction.
    static func friendly(_ instruction: String) -> String {
        let lower = instruction.lowercased()
        if lower.hasPrefix("from") { return "Downloading Ubuntu 24.04" }
        if lower.contains("unminimize") || lower.contains("man-db") { return "Restoring manual pages" }
        if lower.contains("--download-only") { return "Caching packages for offline lessons" }
        if lower.contains("apt-get install") { return "Installing Linux tools" }
        if lower.contains("useradd") || lower.contains("sudoers") { return "Creating your learner account" }
        if lower.hasPrefix("copy") { return "Adding course files" }
        return "Building the course image"
    }
}
