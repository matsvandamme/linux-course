import Foundation
import Testing
@testable import ContainerKit

/// Exercises the real runner against /bin/sh, so it covers the actual Process plumbing.
struct FoundationProcessRunnerTests {
    let runner = FoundationProcessRunner()
    let sh = URL(filePath: "/bin/sh")

    @Test func capturesStdoutStderrAndExitCode() async throws {
        let output = try await runner.run(ProcessRequest(executable: sh, arguments: ["-c", "echo out; echo err >&2; exit 3"]))
        #expect(output.stdout == "out\n")
        #expect(output.stderr == "err\n")
        #expect(output.exitCode == 3)
    }

    @Test func pipesStandardInput() async throws {
        let output = try await runner.run(ProcessRequest(executable: sh, arguments: ["-s"], standardInput: Data("echo from-stdin\n".utf8)))
        #expect(output.stdout == "from-stdin\n")
    }

    @Test func passesOnlyTheGivenEnvironment() async throws {
        let output = try await runner.run(ProcessRequest(executable: sh, arguments: ["-c", "echo \"$GREETING-${HOME:-unset}\""],
                                                         environment: ["GREETING": "hi"]))
        #expect(output.stdout == "hi-unset\n")
    }

    @Test func largeOutputDoesNotDeadlock() async throws {
        let output = try await runner.run(ProcessRequest(executable: sh, arguments: ["-c", "head -c 300000 /dev/zero | tr '\\0' x"]))
        #expect(output.standardOutput.count == 300_000)
    }

    @Test func timesOutAndKillsTheChild() async throws {
        let clock = ContinuousClock()
        let start = clock.now
        await #expect(throws: ProcessError.timedOut) {
            _ = try await runner.run(ProcessRequest(executable: sh, arguments: ["-c", "sleep 30"], timeout: .milliseconds(200)))
        }
        #expect(clock.now - start < .seconds(5))
    }

    @Test func cancellationTerminatesTheChild() async throws {
        let task = Task { try await runner.run(ProcessRequest(executable: sh, arguments: ["-c", "sleep 30"])) }
        try await Task.sleep(for: .milliseconds(200))
        task.cancel()
        let clock = ContinuousClock()
        let start = clock.now
        let output = try? await task.value
        #expect(clock.now - start < .seconds(5))
        #expect(output?.exitCode != 0)
    }

    @Test func missingExecutableFailsToLaunch() async {
        await #expect(throws: ProcessError.self) {
            _ = try await runner.run(ProcessRequest(executable: URL(filePath: "/nonexistent/tool"), arguments: []))
        }
    }

    @Test func streamsLinesThenExit() async throws {
        var events: [ProcessEvent] = []
        for try await event in runner.stream(ProcessRequest(executable: sh, arguments: ["-c", "echo a; echo b >&2; echo c; exit 2"])) {
            events.append(event)
        }
        #expect(events.last == .exited(2))
        #expect(events.filter { if case .stdout = $0 { true } else { false } } == [.stdout("a"), .stdout("c")])
        #expect(events.contains(.stderr("b")))
    }
}
