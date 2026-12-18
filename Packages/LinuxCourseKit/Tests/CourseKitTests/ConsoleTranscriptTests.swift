import Testing
@testable import CourseKit

struct ConsoleTranscriptTests {
    @Test func splitsCommandsAndOutput() {
        let transcript = ConsoleTranscript("$ whoami\nlearner\n$ pwd\n/home/learner")
        #expect(transcript.steps == [
            .init(command: "whoami", output: "learner"),
            .init(command: "pwd", output: "/home/learner"),
        ])
    }

    @Test func joinsContinuationLines() {
        let transcript = ConsoleTranscript("$ printf '%s\\n' \\\n  one two\none\ntwo")
        #expect(transcript.steps == [.init(command: "printf '%s\\n' \\\n  one two", output: "one\ntwo")])
    }

    @Test func outputLinesStartingWithHashAreOutput() {
        let transcript = ConsoleTranscript("$ head -1 /etc/fstab\n# /etc/fstab: static file system information.")
        #expect(transcript.steps.count == 1)
        #expect(transcript.steps[0].output.hasPrefix("# /etc/fstab"))
    }

    @Test func heredocBodiesBelongToTheCommand() {
        let transcript = ConsoleTranscript("$ cat <<'EOF' > notes.txt\nhello $USER\n$ not a prompt\nEOF\n$ cat notes.txt\nhello $USER\n$ cat <<-END\n\tindented\n\tEND\nindented")
        #expect(transcript.steps.map(\.command) == [
            "cat <<'EOF' > notes.txt\nhello $USER\n$ not a prompt\nEOF",
            "cat notes.txt",
            "cat <<-END\n\tindented\n\tEND",
        ])
        #expect(transcript.steps[1].output == "hello $USER")
        #expect(transcript.steps[2].output == "indented")
    }

    @Test func hereStringsAndQuotedArrowsAreNotHeredocs() {
        #expect(ConsoleTranscript.heredocDelimiters(in: "tr a-z A-Z <<< 'x'").isEmpty)
        #expect(ConsoleTranscript.heredocDelimiters(in: "echo '<<EOF'").isEmpty)
        #expect(ConsoleTranscript.heredocDelimiters(in: "cat <<A <<-'B'").map(\.delimiter) == ["A", "B"])
    }

    @Test func textBeforeTheFirstPromptIsIgnored() {
        #expect(ConsoleTranscript("note\n$ ls").steps == [.init(command: "ls", output: "")])
    }

    @Test func codeBlockAttributes() {
        let block = CodeBlock(infoString: "console exit=2", content: "$ ls /nope")
        #expect(block.expectedFinalExitStatus == 2)
        #expect(!block.verifiesOutput)
        #expect(CodeBlock(infoString: "text", content: "x").isRunnable == false)
        #expect(CodeBlock(infoString: "bash", content: "echo hi").runnableText == "echo hi")
        #expect(CodeBlock(infoString: "", content: "x").language == .text)
    }
}
