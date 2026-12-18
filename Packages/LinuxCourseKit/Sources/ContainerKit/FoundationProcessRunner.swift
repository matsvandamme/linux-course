import Foundation

/// Runs real processes with `Foundation.Process`. Never blocks waiting for exit:
/// termination is observed through `terminationHandler`, output through `readabilityHandler` chunks.
public struct FoundationProcessRunner: ProcessRunning {
    public init() {}

    /// Grace period between SIGTERM and SIGKILL.
    static let killGrace: Duration = .seconds(2)

    public func run(_ request: ProcessRequest) async throws -> ProcessOutput {
        let launched = try Self.launch(request)
        let pid = launched.pid
        // The Process must outlive the child: if it's deallocated first, Foundation stops
        // monitoring the child and `terminationHandler` never fires (seen as rare hangs).
        defer { withExtendedLifetime(launched.process) {} }

        return try await withTaskCancellationHandler {
            try await withThrowingTaskGroup(of: Part.self) { group in
                group.addTask { .stdout(await Self.collect(launched.stdout)) }
                group.addTask { .stderr(await Self.collect(launched.stderr)) }
                group.addTask {
                    for await status in launched.exit { return .exit(status) }
                    return .exit(-1)
                }
                if let timeout = request.timeout {
                    group.addTask {
                        try await Task.sleep(for: timeout)
                        return .timedOut
                    }
                }
                var output = ProcessOutput(exitCode: -1)
                var received = 0
                while let part = try await group.next() {
                    switch part {
                    case .stdout(let data): output.standardOutput = data
                    case .stderr(let data): output.standardError = data
                    case .exit(let status): output.exitCode = status
                    case .timedOut:
                        Self.terminate(pid)
                        throw ProcessError.timedOut
                    }
                    received += 1
                    if received == 3 {
                        group.cancelAll()
                        break
                    }
                }
                return output
            }
        } onCancel: {
            Self.terminate(pid)
        }
    }

    public func stream(_ request: ProcessRequest) -> AsyncThrowingStream<ProcessEvent, any Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let launched = try Self.launch(request)
                    defer { withExtendedLifetime(launched.process) {} }
                    try await withTaskCancellationHandler {
                        try await withThrowingTaskGroup(of: Void.self) { group in
                            group.addTask {
                                for await line in Self.lines(launched.stdout) { continuation.yield(.stdout(line)) }
                            }
                            group.addTask {
                                for await line in Self.lines(launched.stderr) { continuation.yield(.stderr(line)) }
                            }
                            try await group.waitForAll()
                        }
                        for await status in launched.exit {
                            continuation.yield(.exited(status))
                            break
                        }
                        continuation.finish()
                    } onCancel: {
                        Self.terminate(launched.pid)
                    }
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    // MARK: - Internals

    private enum Part: Sendable {
        case stdout(Data), stderr(Data), exit(Int32), timedOut
    }

    private struct Launched: Sendable {
        /// Kept so the Process (Sendable in the macOS SDK) lives until the child has exited.
        let process: Process
        var pid: Int32
        var stdout: AsyncStream<Data>
        var stderr: AsyncStream<Data>
        var exit: AsyncStream<Int32>
    }

    private static func launch(_ request: ProcessRequest) throws -> Launched {
        let process = Process()
        process.executableURL = request.executable
        process.arguments = request.arguments
        process.environment = request.environment

        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe
        let stdinPipe: Pipe? = request.standardInput == nil ? nil : Pipe()
        process.standardInput = stdinPipe ?? FileHandle.nullDevice

        let (exit, exitContinuation) = AsyncStream<Int32>.makeStream(bufferingPolicy: .bufferingNewest(1))
        process.terminationHandler = { finished in
            exitContinuation.yield(finished.terminationStatus)
            exitContinuation.finish()
        }

        do {
            try process.run()
        } catch {
            throw ProcessError.launchFailed(error.localizedDescription)
        }

        if let stdinPipe, let input = request.standardInput {
            let writer = stdinPipe.fileHandleForWriting
            // Scripts are a few KB, well under the pipe buffer, so this write does not block.
            try? writer.write(contentsOf: input)
            try? writer.close()
        }

        return Launched(
            process: process,
            pid: process.processIdentifier,
            stdout: chunks(stdoutPipe.fileHandleForReading),
            stderr: chunks(stderrPipe.fileHandleForReading),
            exit: exit
        )
    }

    /// Delivers a pipe's output as chunks until EOF. The handler runs on a Foundation-owned queue,
    /// so no cooperative thread ever blocks in `read(2)`.
    private static func chunks(_ handle: FileHandle) -> AsyncStream<Data> {
        AsyncStream { continuation in
            handle.readabilityHandler = { handle in
                let data = handle.availableData
                if data.isEmpty {
                    handle.readabilityHandler = nil
                    continuation.finish()
                } else {
                    continuation.yield(data)
                }
            }
        }
    }

    private static func collect(_ chunks: AsyncStream<Data>) async -> Data {
        var data = Data()
        for await chunk in chunks { data.append(chunk) }
        return data
    }

    /// Splits chunked output into lines (without terminators); a final unterminated line is kept.
    static func lines(_ chunks: AsyncStream<Data>) -> AsyncStream<String> {
        AsyncStream { continuation in
            let task = Task {
                var buffer = Data()
                for await chunk in chunks {
                    buffer.append(chunk)
                    while let newline = buffer.firstIndex(of: UInt8(ascii: "\n")) {
                        continuation.yield(String(decoding: buffer[buffer.startIndex..<newline], as: UTF8.self))
                        buffer.removeSubrange(buffer.startIndex...newline)
                    }
                }
                if !buffer.isEmpty { continuation.yield(String(decoding: buffer, as: UTF8.self)) }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private static func terminate(_ pid: Int32) {
        guard pid > 0 else { return }
        kill(pid, SIGTERM)
        Task.detached {
            // Escalate if the child ignored SIGTERM. Detached: must outlive the cancelled caller.
            try? await Task.sleep(for: killGrace)
            if kill(pid, 0) == 0 { kill(pid, SIGKILL) }
        }
    }
}
