import Foundation

public enum EngineStatus: Sendable, Equatable {
    case notInstalled
    case daemonUnavailable(EngineProblem)
    case ready(version: String, docker: URL)
}

public enum EngineProblem: Sendable, Equatable {
    case notRunning
    case permissionDenied
    case other(String)

    /// Classifies `docker version` stderr into something the setup screen can explain in plain words.
    public static func classify(stderr: String) -> EngineProblem {
        let text = stderr.lowercased()
        if text.contains("permission denied") { return .permissionDenied }
        let notRunningMarkers = [
            "cannot connect to the docker daemon",
            "failed to connect to the docker api",
            "is the docker daemon running",
            "no such file or directory",
            "connection refused",
        ]
        if notRunningMarkers.contains(where: text.contains) { return .notRunning }
        return .other(stderr.trimmingCharacters(in: .whitespacesAndNewlines))
    }
}

public enum ImageStatus: Sendable, Equatable {
    case missing
    case outdated(installed: [String])
    case ready
}

public enum ContainerState: Sendable, Equatable {
    case stopped
    case starting
    case ready
    case unavailable(String)
}

public struct ContainerSnapshot: Sendable, Equatable {
    public var id: String
    public var name: String
    public var isRunning: Bool
    public var imageVersion: String?

    public init(id: String, name: String, isRunning: Bool, imageVersion: String?) {
        self.id = id
        self.name = name
        self.isRunning = isRunning
        self.imageVersion = imageVersion
    }
}

public struct BuildProgress: Sendable, Equatable {
    public var step: Int
    public var totalSteps: Int
    public var message: String
    public var logLine: String

    public init(step: Int, totalSteps: Int, message: String, logLine: String) {
        self.step = step
        self.totalSteps = totalSteps
        self.message = message
        self.logLine = logLine
    }

    public var fraction: Double {
        totalSteps > 0 ? min(1, Double(step) / Double(totalSteps)) : 0
    }
}

public struct CheckResult: Sendable, Equatable {
    public enum Outcome: Sendable, Equatable { case passed, failed, errored }
    public var outcome: Outcome
    public var message: String
    public var duration: Duration

    public static let maximumMessageLength = 600

    public init(outcome: Outcome, message: String, duration: Duration) {
        self.outcome = outcome
        self.message = message
        self.duration = duration
    }
}

public struct TerminalLaunch: Sendable, Equatable {
    public var executable: URL
    public var arguments: [String]
    public var environment: [String: String]

    public init(executable: URL, arguments: [String], environment: [String: String]) {
        self.executable = executable
        self.arguments = arguments
        self.environment = environment
    }
}

public enum ContainerServiceError: Error, Sendable, Equatable, CustomStringConvertible {
    case dockerNotFound
    case engineUnavailable(EngineProblem)
    /// A resource with our name exists but does not carry our label; we never touch it.
    case nameConflict(kind: String, name: String)
    case commandFailed(command: String, exitCode: Int32, stderr: String)
    case containerDidNotBecomeReady
    case scriptMissing(String)
    case setupFailed(exercise: String, output: String)
    case resetFailed(output: String)

    public var description: String {
        switch self {
        case .dockerNotFound: "The docker command could not be found."
        case .engineUnavailable(let problem): "The Docker engine is unavailable (\(problem))."
        case .nameConflict(let kind, let name): "A \(kind) named \(name) already exists and was not created by Linux Course."
        case .commandFailed(let command, let code, let stderr): "docker \(command) failed (\(code)): \(stderr)"
        case .containerDidNotBecomeReady: "The Linux environment did not become ready in time."
        case .scriptMissing(let path): "Missing script \(path)."
        case .setupFailed(let exercise, let output): "Setting up \(exercise) failed: \(output)"
        case .resetFailed(let output): "Resetting the lesson failed: \(output)"
        }
    }
}
