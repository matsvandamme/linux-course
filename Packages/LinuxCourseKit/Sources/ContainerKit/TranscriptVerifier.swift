import Foundation
import CourseKit

/// Runs a lesson's `console` block the way a learner would and compares the result
/// (ARCHITECTURE.md §13 step 3). Each block runs in a fresh interactive login shell in `~`,
/// so Ubuntu's aliases and settings apply exactly as in the app's terminal.
public enum TranscriptVerifier {
    public struct StepResult: Sendable, Equatable {
        public var command: String
        public var expectedOutput: String
        public var actualOutput: String
        public var expectedExitStatus: Int32
        public var actualExitStatus: Int32?
        public var comparesOutput: Bool

        public var passed: Bool {
            actualExitStatus == expectedExitStatus
                && (!comparesOutput || TranscriptVerifier.normalize(actualOutput) == TranscriptVerifier.normalize(expectedOutput))
        }
    }

    static func beginMarker(_ index: Int) -> String { "@@LC-BEGIN \(index)@@" }
    static let endPrefix = "@@LC-END "

    /// The script piped to `bash -lic 'source /dev/stdin'`. stderr is merged per command,
    /// as a terminal would show it; the shell's own job-control notices stay on stderr.
    public static func script(for transcript: ConsoleTranscript) -> String {
        var lines: [String] = []
        for (index, step) in transcript.steps.enumerated() {
            lines.append("printf '\\n%s\\n' '\(beginMarker(index))'")
            lines.append("{ \(step.command)")
            lines.append("} 2>&1")
            lines.append("printf '\\n\(endPrefix)\(index) %d@@\\n' \"$?\"")
        }
        return lines.joined(separator: "\n") + "\n"
    }

    /// Splits captured stdout back into per-command output and exit status.
    public static func results(for block: CodeBlock, stdout: String) -> [StepResult] {
        guard let transcript = block.transcript else { return [] }
        let lines = stdout.components(separatedBy: "\n")
        return transcript.steps.enumerated().map { index, step in
            var output: [String] = []
            var status: Int32?
            if let start = lines.firstIndex(of: beginMarker(index)) {
                for line in lines[(start + 1)...] {
                    if line.hasPrefix("\(endPrefix)\(index) "), line.hasSuffix("@@") {
                        status = Int32(line.dropFirst("\(endPrefix)\(index) ".count).dropLast(2))
                        break
                    }
                    output.append(line)
                }
            }
            let isLast = index == transcript.steps.count - 1
            return StepResult(
                command: step.command,
                expectedOutput: step.output,
                actualOutput: output.joined(separator: "\n"),
                expectedExitStatus: isLast ? Int32(block.expectedFinalExitStatus) : 0,
                actualExitStatus: status,
                comparesOutput: block.verifiesOutput
            )
        }
    }

    /// Trailing whitespace and leading/trailing blank lines don't count.
    static func normalize(_ text: String) -> String {
        text.components(separatedBy: "\n")
            .map { line in String(line.reversed().drop(while: \.isWhitespace).reversed()) }
            .drop(while: \.isEmpty)
            .reversed().drop(while: \.isEmpty).reversed()
            .joined(separator: "\n")
    }
}
