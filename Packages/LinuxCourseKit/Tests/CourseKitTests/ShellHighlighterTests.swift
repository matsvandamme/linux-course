import Testing
@testable import CourseKit

struct ShellHighlighterTests {
    typealias Kind = ShellToken.Kind

    func tokens(_ source: String, mode: ShellHighlighter.Mode = .script) -> [(Kind, String)] {
        ShellHighlighter.tokens(for: source, mode: mode).map { ($0.kind, String(source[$0.range])) }
    }

    func expect(_ source: String, mode: ShellHighlighter.Mode = .script, _ expected: [(Kind, String)],
                sourceLocation: SourceLocation = #_sourceLocation) {
        let actual = tokens(source, mode: mode)
        #expect(actual.map(\.0) == expected.map(\.0), "kinds for \(source)", sourceLocation: sourceLocation)
        #expect(actual.map(\.1) == expected.map(\.1), "texts for \(source)", sourceLocation: sourceLocation)
    }

    @Test func commandFlagsAndArguments() {
        expect("ls -la --color=auto ~/notes", [(.command, "ls"), (.flag, "-la"), (.flag, "--color=auto"), (.plain, "~/notes")])
    }

    @Test func pipelinesStartNewCommands() {
        expect("ps aux | grep -v grep && echo done", [
            (.command, "ps"), (.plain, "aux"), (.operator, "|"), (.command, "grep"), (.flag, "-v"), (.plain, "grep"),
            (.operator, "&&"), (.command, "echo"), (.plain, "done"),
        ])
    }

    @Test func strings() {
        expect(#"echo 'single $HOME' "double $USER!""#, [
            (.command, "echo"), (.string, "'single $HOME'"), (.string, "\"double "), (.variable, "$USER"), (.string, "!\""),
        ])
        expect("printf $'a\\tb'", [(.command, "printf"), (.string, "$'a\\tb'")])
    }

    @Test func variables() {
        expect("echo $HOME ${PATH%%:*} $1 $? $@", [
            (.command, "echo"), (.variable, "$HOME"), (.variable, "${PATH%%:*}"), (.variable, "$1"), (.variable, "$?"), (.variable, "$@"),
        ])
    }

    @Test func commandSubstitutionStartsACommand() {
        expect("echo \"Today is $(date +%A)\"", [(.command, "echo"), (.string, "\"Today is "), (.variable, "$(date +%A)"), (.string, "\"")])
        expect("cd $(dirname x)", [(.command, "cd"), (.operator, "$("), (.command, "dirname"), (.plain, "x"), (.operator, ")")])
    }

    @Test func comments() {
        expect("ls # list files", [(.command, "ls"), (.comment, "# list files")])
        expect("echo a#b", [(.command, "echo"), (.plain, "a#b")])
        expect("echo '#not a comment'", [(.command, "echo"), (.string, "'#not a comment'")])
    }

    @Test func redirections() {
        expect("sort names.txt > sorted.txt 2>/dev/null", [
            (.command, "sort"), (.plain, "names.txt"), (.operator, ">"), (.plain, "sorted.txt"), (.operator, "2>"), (.plain, "/dev/null"),
        ])
        expect("cmd >>log 2>&1", [(.command, "cmd"), (.operator, ">>"), (.plain, "log"), (.operator, "2>&1")])
    }

    @Test func sudoWrapsACommand() {
        expect("sudo -u root apt install tree", [
            (.command, "sudo"), (.flag, "-u"), (.plain, "root"), (.command, "apt"), (.plain, "install"), (.plain, "tree"),
        ])
    }

    @Test func assignmentsAtCommandPosition() {
        expect("LANG=C sort file", [(.variable, "LANG"), (.operator, "="), (.plain, "C"), (.command, "sort"), (.plain, "file")])
        expect("name=\"Ada\"", [(.variable, "name"), (.operator, "="), (.string, "\"Ada\"")])
    }

    @Test func keywordsAndControlFlow() {
        expect("for f in *.txt; do wc -l \"$f\"; done", [
            (.keyword, "for"), (.variable, "f"), (.keyword, "in"), (.plain, "*.txt"), (.operator, ";"),
            (.keyword, "do"), (.command, "wc"), (.flag, "-l"), (.string, "\""), (.variable, "$f"), (.string, "\""),
            (.operator, ";"), (.keyword, "done"),
        ])
        expect("if [[ -f x ]]; then echo y; fi", [
            (.keyword, "if"), (.keyword, "[["), (.flag, "-f"), (.plain, "x"), (.plain, "]]"), (.operator, ";"),
            (.keyword, "then"), (.command, "echo"), (.plain, "y"), (.operator, ";"), (.keyword, "fi"),
        ])
    }

    @Test func lineContinuationKeepsTheCommand() {
        expect("tar -czf a.tgz \\\n  notes/", [(.command, "tar"), (.flag, "-czf"), (.plain, "a.tgz"), (.plain, "notes/")])
    }

    @Test func newlinesResetCommandPosition() {
        expect("cd /tmp\npwd", [(.command, "cd"), (.plain, "/tmp"), (.command, "pwd")])
    }

    @Test func heredocBodiesAreStrings() {
        expect("cat <<'EOF' > notes.txt\nhello $USER\nEOF\nls", [
            (.command, "cat"), (.operator, "<<"), (.plain, "'EOF'"), (.operator, ">"), (.plain, "notes.txt"),
            (.string, "hello $USER"), (.plain, "EOF"), (.command, "ls"),
        ])
    }

    @Test func consoleTranscripts() {
        expect("$ whoami\nlearner\n$ ls -a", mode: .console, [
            (.prompt, "$"), (.command, "whoami"), (.output, "learner"), (.prompt, "$"), (.command, "ls"), (.flag, "-a"),
        ])
    }

    @Test func consoleHeredocBodyIsNotOutput() {
        let kinds = tokens("$ cat <<EOF\nbody line\nEOF\nresult", mode: .console)
        #expect(kinds.contains { $0.0 == .string && $0.1 == "body line" })
        #expect(kinds.last.map { $0.0 == .output && $0.1 == "result" } == true)
    }

    @Test func consoleContinuationLines() {
        expect("$ echo a \\\n  b\na b", mode: .console, [
            (.prompt, "$"), (.command, "echo"), (.plain, "a"), (.plain, "b"), (.output, "a b"),
        ])
    }

    @Test func consoleOutputThatLooksLikeShellIsOutput() {
        expect("$ cat x\n# comment-looking output | with pipe", mode: .console, [
            (.prompt, "$"), (.command, "cat"), (.plain, "x"), (.output, "# comment-looking output | with pipe"),
        ])
    }

    @Test func neverCrashesOnOddInput() {
        for source in ["", "'", "\"", "$", "${", "$(", "<<", "\\", "a\\", "| |", "$ ", "\n\n", "echo \"$(a \"b\")\""] {
            _ = ShellHighlighter.tokens(for: source, mode: .script)
            _ = ShellHighlighter.tokens(for: source, mode: .console)
        }
    }

    @Test func tokensNeverOverlapAndStayInBounds() {
        let source = "$ for x in a b; do echo \"$x\" | tr a-z A-Z >> out; done # loop\nA\nB"
        let tokens = ShellHighlighter.tokens(for: source, mode: .console)
        for (a, b) in zip(tokens, tokens.dropFirst()) {
            #expect(a.range.upperBound <= b.range.lowerBound)
        }
        #expect(tokens.allSatisfy { $0.range.upperBound <= source.endIndex })
    }
}
