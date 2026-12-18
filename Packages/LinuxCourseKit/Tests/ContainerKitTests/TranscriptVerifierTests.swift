import Foundation
import Testing
@testable import ContainerKit
@testable import CourseKit

struct TranscriptVerifierTests {
    /// Runs the generated script through the Mac's real bash, standing in for `docker exec … bash -lic`.
    func runLocally(_ block: CodeBlock) async throws -> [TranscriptVerifier.StepResult] {
        let script = TranscriptVerifier.script(for: try #require(block.transcript))
        let output = try await FoundationProcessRunner().run(ProcessRequest(
            executable: URL(filePath: "/bin/bash"), arguments: ["-c", "source /dev/stdin"],
            environment: ["PATH": "/usr/bin:/bin", "HOME": "/tmp"], standardInput: Data(script.utf8), timeout: .seconds(10)))
        return TranscriptVerifier.results(for: block, stdout: output.stdout)
    }

    @Test func matchingTranscriptPasses() async throws {
        let block = CodeBlock(infoString: "console verify=output", content: "$ echo Hello, Linux\nHello, Linux\n$ printf '[%s]\\n' a \"b c\"\n[a]\n[b c]")
        let results = try await runLocally(block)
        #expect(results.count == 2)
        #expect(results.allSatisfy { $0.passed })
    }

    @Test func stateCarriesAcrossCommandsInABlock() async throws {
        let block = CodeBlock(infoString: "console verify=output", content: "$ cd /tmp\n$ cd /usr\n$ pwd\n/usr\n$ cd -\n/tmp")
        let results = try await runLocally(block)
        #expect(results.map(\.passed) == [true, true, true, true], "\(results)")
    }

    @Test func wrongOutputFailsOnlyWhenVerified() async throws {
        let verified = CodeBlock(infoString: "console verify=output", content: "$ echo actual\nexpected")
        let verifiedResult = try await runLocally(verified)
        #expect(verifiedResult.first?.passed == false)
        let unverified = CodeBlock(infoString: "console", content: "$ echo actual\nexpected")
        let unverifiedResult = try await runLocally(unverified)
        #expect(unverifiedResult.first?.passed == true)
    }

    @Test func stderrIsPartOfTheOutputAndExitCodesAreChecked() async throws {
        let failing = CodeBlock(infoString: "console exit=1", content: "$ ls /definitely-not-here")
        let failingResults = try await runLocally(failing)
        let result = try #require(failingResults.first)
        #expect(result.actualExitStatus == 1)
        #expect(result.passed)
        #expect(result.actualOutput.contains("definitely-not-here"))

        let unexpected = CodeBlock(infoString: "console", content: "$ false\n$ true")
        let results = try await runLocally(unexpected)
        #expect(results.map(\.passed) == [false, true])
    }

    @Test func multiLineCommandsAndHeredocs() async throws {
        let block = CodeBlock(infoString: "console verify=output",
                              content: "$ cat <<'EOF'\nliteral $HOME\nEOF\nliteral $HOME\n$ echo one \\\n  two\none two")
        let transcript = try #require(block.transcript)
        #expect(transcript.steps.map(\.command) == ["cat <<'EOF'\nliteral $HOME\nEOF", "echo one \\\n  two"])
        let results = try await runLocally(block)
        #expect(results.map(\.passed) == [true, true], "\(results)")
    }

    @Test func normalisationIgnoresTrailingWhitespaceAndBlankEdges() {
        #expect(TranscriptVerifier.normalize("\n a  \nb\t\n\n") == " a\nb")
    }
}

struct ImageVersionTests {
    @Test func hashIsStableAndChangesWithContent() throws {
        let dir = FileManager.default.temporaryDirectory.appending(path: "ctx-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: dir.appending(path: "rootfs/etc"), withIntermediateDirectories: true)
        try "FROM ubuntu:24.04\n".write(to: dir.appending(path: "Dockerfile"), atomically: true, encoding: .utf8)
        try "x\n".write(to: dir.appending(path: "rootfs/etc/motd"), atomically: true, encoding: .utf8)
        let first = try ImageVersion.compute(contextDirectory: dir)
        #expect(first.count == 12)
        #expect(try ImageVersion.compute(contextDirectory: dir) == first)
        try "y\n".write(to: dir.appending(path: "rootfs/etc/motd"), atomically: true, encoding: .utf8)
        #expect(try ImageVersion.compute(contextDirectory: dir) != first)
    }

    @Test func scratchContainersUseTheirOwnVolume() {
        let commands = DockerCommands(configuration: ContainerServiceTests.configuration)
        let args = commands.run(lab: .standard, name: "linuxcourse-verify-x", role: .verify,
                                placement: ContainerPlacement(volume: "linuxcourse-verify-x", extraLabels: ["com.linuxcourse.verify-run=r"]))
        #expect(args.contains("com.linuxcourse.role=verify"))
        #expect(args.contains("com.linuxcourse.verify-run=r"))
        #expect(args.contains("type=volume,src=linuxcourse-verify-x,dst=/home/learner"))
        #expect(!args.contains { $0.contains("src=linuxcourse-home") })
    }

}
