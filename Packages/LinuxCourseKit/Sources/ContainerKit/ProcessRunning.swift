import Foundation

public struct ProcessRequest: Sendable, Hashable {
    public var executable: URL
    public var arguments: [String]
    public var environment: [String: String]
    /// Piped to the child's stdin, then closed. Scripts are sent this way, never copied into containers.
    public var standardInput: Data?
    public var timeout: Duration?

    public init(
        executable: URL, arguments: [String], environment: [String: String] = [:],
        standardInput: Data? = nil, timeout: Duration? = nil
    ) {
        self.executable = executable
        self.arguments = arguments
        self.environment = environment
        self.standardInput = standardInput
        self.timeout = timeout
    }
}

public struct ProcessOutput: Sendable, Equatable {
    public var exitCode: Int32
    public var standardOutput: Data
    public var standardError: Data

    public init(exitCode: Int32, standardOutput: Data = Data(), standardError: Data = Data()) {
        self.exitCode = exitCode
        self.standardOutput = standardOutput
        self.standardError = standardError
    }

    public init(exitCode: Int32, stdout: String, stderr: String = "") {
        self.init(exitCode: exitCode, standardOutput: Data(stdout.utf8), standardError: Data(stderr.utf8))
    }

    public var stdout: String { String(decoding: standardOutput, as: UTF8.self) }
    public var stderr: String { String(decoding: standardError, as: UTF8.self) }
    public var succeeded: Bool { exitCode == 0 }
}

public enum ProcessEvent: Sendable, Equatable {
    case stdout(String)
    case stderr(String)
    case exited(Int32)
}

public enum ProcessError: Error, Sendable, Equatable {
    case launchFailed(String)
    case timedOut
}

/// The seam between ContainerKit and the operating system. Tests substitute a mock.
public protocol ProcessRunning: Sendable {
    /// Runs to completion. Cancellation and timeouts terminate the child process.
    func run(_ request: ProcessRequest) async throws -> ProcessOutput
    /// Streams output line by line, finishing with `.exited`.
    func stream(_ request: ProcessRequest) -> AsyncThrowingStream<ProcessEvent, any Error>
}
