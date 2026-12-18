import Foundation

public struct ShellToken: Sendable, Equatable {
    public enum Kind: String, Sendable, CaseIterable {
        case prompt, command, keyword, flag, string, variable, comment, `operator`, output, plain
    }

    public var kind: Kind
    public var range: Range<String.Index>

    public init(_ kind: Kind, _ range: Range<String.Index>) {
        self.kind = kind
        self.range = range
    }
}

/// A hand-written tokenizer for bash command lines and scripts (ARCHITECTURE.md §9.4).
/// It is deliberately forgiving: any input produces tokens, and unknown text is `plain`.
public enum ShellHighlighter {
    public enum Mode: Sendable { case console, script }

    public static func tokens(for source: String, mode: Mode) -> [ShellToken] {
        switch mode {
        case .script:
            var lexer = Lexer(source: source, range: source.startIndex..<source.endIndex)
            return lexer.run()
        case .console:
            return consoleTokens(source)
        }
    }

    /// Console transcripts: `$ ` lines are highlighted as shell (with continuations), the rest is output.
    static func consoleTokens(_ source: String) -> [ShellToken] {
        var tokens: [ShellToken] = []
        var lineStart = source.startIndex
        var commandStart: String.Index?
        var openHeredocs: [(delimiter: String, stripTabs: Bool)] = []

        func lineEnd(from start: String.Index) -> String.Index {
            source[start...].firstIndex(of: "\n") ?? source.endIndex
        }

        while lineStart < source.endIndex || (lineStart == source.endIndex && commandStart != nil) {
            let end = lineEnd(from: lineStart)
            let line = source[lineStart..<end]
            if let start = commandStart {
                // Continuation of a multi-line command, or a here-document body.
                if let heredoc = openHeredocs.first {
                    let candidate = heredoc.stripTabs ? String(line.drop(while: { $0 == "\t" })) : String(line)
                    if candidate == heredoc.delimiter { openHeredocs.removeFirst() }
                } else {
                    openHeredocs = ConsoleTranscript.heredocDelimiters(in: String(line))
                }
                if openHeredocs.isEmpty && !line.hasSuffix("\\") {
                    var lexer = Lexer(source: source, range: start..<end)
                    tokens += lexer.run()
                    commandStart = nil
                }
            } else if line.hasPrefix(ConsoleTranscript.prompt) {
                let promptEnd = source.index(lineStart, offsetBy: ConsoleTranscript.prompt.count)
                tokens.append(ShellToken(.prompt, lineStart..<source.index(before: promptEnd)))
                openHeredocs = ConsoleTranscript.heredocDelimiters(in: String(line.dropFirst(ConsoleTranscript.prompt.count)))
                if line.hasSuffix("\\") || !openHeredocs.isEmpty {
                    commandStart = promptEnd
                } else {
                    var lexer = Lexer(source: source, range: promptEnd..<end)
                    tokens += lexer.run()
                }
            } else if !line.trimmingCharacters(in: .whitespaces).isEmpty {
                tokens.append(ShellToken(.output, lineStart..<end))
            }
            if end == source.endIndex {
                if let start = commandStart {
                    var lexer = Lexer(source: source, range: start..<end)
                    tokens += lexer.run()
                }
                break
            }
            lineStart = source.index(after: end)
        }
        return tokens
    }

    static let keywords: Set<String> = [
        "if", "then", "else", "elif", "fi", "for", "while", "until", "do", "done",
        "case", "esac", "in", "function", "select", "time", "!", "{", "}", "[[", "]]",
    ]
    /// Keywords after which the next word is in command position.
    static let commandIntroducingKeywords: Set<String> = [
        "if", "then", "else", "elif", "while", "until", "do", "time", "!", "{",
    ]
    /// Prefix commands whose argument is itself a command.
    static let wrapperCommands: Set<String> = ["sudo", "exec", "command", "builtin", "nohup", "env", "xargs", "watch", "nice", "time"]
    /// `sudo` options that take a value (so the value is not mistaken for the command).
    static let sudoOptionsWithValue: Set<String> = ["-u", "-g", "-C", "-D", "-h", "-p", "-r", "-t", "-U"]

    struct Lexer {
        let source: String
        let range: Range<String.Index>
        var i: String.Index
        var tokens: [ShellToken] = []
        var expectCommand = true
        /// Inside a `case … in` pattern list, `)` ends a pattern and starts a command.
        var caseDepth = 0
        var afterWrapper: String?
        var skipNextWordAsValue = false
        var pendingHeredocs: [(delimiter: String, stripTabs: Bool)] = []
        var forLoopVariable = false

        init(source: String, range: Range<String.Index>) {
            self.source = source
            self.range = range
            self.i = range.lowerBound
        }

        var end: String.Index { range.upperBound }
        func peek(_ offset: Int = 0) -> Character? {
            guard let idx = source.index(i, offsetBy: offset, limitedBy: end), idx < end else { return nil }
            return source[idx]
        }

        mutating func emit(_ kind: ShellToken.Kind, from start: String.Index) {
            guard start < i else { return }
            tokens.append(ShellToken(kind, start..<i))
        }

        static let operatorChars: Set<Character> = ["|", "&", ";", "<", ">", "(", ")"]
        static func isWordBreak(_ c: Character) -> Bool {
            c.isWhitespace || operatorChars.contains(c) || c == "'" || c == "\"" || c == "`"
        }

        mutating func run() -> [ShellToken] {
            while i < end {
                let c = source[i]
                if c == "\n" {
                    i = source.index(after: i)
                    expectCommand = true
                    afterWrapper = nil
                    if !pendingHeredocs.isEmpty { readHeredocBodies() }
                } else if c == "\\" && peek(1) == "\n" {
                    i = source.index(i, offsetBy: 2)
                } else if c.isWhitespace {
                    i = source.index(after: i)
                } else if c == "#" {
                    let start = i
                    while i < end, source[i] != "\n" { i = source.index(after: i) }
                    emit(.comment, from: start)
                } else if c == "'" {
                    readSingleQuoted()
                    wordConsumed()
                } else if c == "\"" {
                    readDoubleQuoted()
                    wordConsumed()
                } else if c == "$" && peek(1) == "'" {
                    let start = i
                    i = source.index(after: i)
                    readSingleQuoted(emitToken: false, allowEscapes: true)
                    emit(.string, from: start)
                    wordConsumed()
                } else if c == "$" && peek(1) == "(" && peek(2) != "(" {
                    let start = i
                    i = source.index(i, offsetBy: 2)
                    emit(.operator, from: start)
                    expectCommand = true
                } else if c == "$" {
                    readVariable()
                    wordConsumed()
                } else if c == "`" {
                    let start = i
                    i = source.index(after: i)
                    emit(.operator, from: start)
                    expectCommand = true
                } else if Self.operatorChars.contains(c) || (c.isNumber && isRedirectAfterDigit()) {
                    readOperator()
                } else {
                    readWord()
                }
            }
            if !pendingHeredocs.isEmpty { readHeredocBodies() }
            return tokens
        }

        func isRedirectAfterDigit() -> Bool {
            guard let next = peek(1) else { return false }
            return next == ">" || next == "<"
        }

        mutating func wordConsumed() {
            if expectCommand && afterWrapper == nil { expectCommand = false }
        }

        mutating func readOperator() {
            let start = i
            let candidates = ["2>&1", "1>&2", ">&2", "&>>", "<<<", "<<-", "2>>", "&&", "||", ";;", ">>", "<<", "&>", "2>", "1>", ">&", "|&", "|", "&", ";", "<", ">", "(", ")"]
            let rest = source[i..<end]
            let op = candidates.first(where: { rest.hasPrefix($0) }) ?? String(source[i])
            i = source.index(i, offsetBy: op.count)
            emit(.operator, from: start)
            switch op {
            case "|", "||", "&&", ";", "&", "|&", "(", "`":
                expectCommand = true
                afterWrapper = nil
            case ";;":
                expectCommand = false
            case ")":
                if caseDepth > 0 { expectCommand = true } else { expectCommand = false }
            case "<<", "<<-":
                readHeredocDelimiter(stripTabs: op == "<<-")
            default:
                // Redirections: the following word is a file name, not a command.
                skipNextWordAsValue = true
            }
        }

        mutating func readHeredocDelimiter(stripTabs: Bool) {
            while i < end, source[i] == " " || source[i] == "\t" { i = source.index(after: i) }
            let start = i
            var delimiter = ""
            while i < end, !source[i].isWhitespace, !Self.operatorChars.contains(source[i]) {
                if source[i] != "'" && source[i] != "\"" { delimiter.append(source[i]) }
                i = source.index(after: i)
            }
            emit(.plain, from: start)
            if !delimiter.isEmpty { pendingHeredocs.append((delimiter, stripTabs)) }
        }

        mutating func readHeredocBodies() {
            for heredoc in pendingHeredocs {
                let bodyStart = i
                var bodyEnd = i
                var terminated = false
                while i < end {
                    let lineEnd = source[i..<end].firstIndex(of: "\n") ?? end
                    var line = Substring(source[i..<lineEnd])
                    if heredoc.stripTabs { line = line.drop(while: { $0 == "\t" }) }
                    if line == heredoc.delimiter {
                        if bodyStart < bodyEnd { tokens.append(ShellToken(.string, bodyStart..<bodyEnd)) }
                        let delimiterStart = i
                        i = lineEnd
                        emit(.plain, from: delimiterStart)
                        if i < end { i = source.index(after: i) }
                        terminated = true
                        break
                    }
                    bodyEnd = lineEnd
                    i = lineEnd < end ? source.index(after: lineEnd) : end
                }
                if !terminated, bodyStart < bodyEnd {
                    tokens.append(ShellToken(.string, bodyStart..<bodyEnd))
                }
            }
            pendingHeredocs = []
            expectCommand = true
        }

        mutating func readSingleQuoted(emitToken: Bool = true, allowEscapes: Bool = false) {
            let start = i
            i = source.index(after: i)
            while i < end {
                if allowEscapes && source[i] == "\\" {
                    i = source.index(after: i)
                    if i < end { i = source.index(after: i) }
                    continue
                }
                if source[i] == "'" {
                    i = source.index(after: i)
                    break
                }
                i = source.index(after: i)
            }
            if emitToken { emit(.string, from: start) }
        }

        mutating func readDoubleQuoted() {
            var segmentStart = i
            i = source.index(after: i)
            while i < end {
                let c = source[i]
                if c == "\\" {
                    i = source.index(after: i)
                    if i < end { i = source.index(after: i) }
                } else if c == "\"" {
                    i = source.index(after: i)
                    break
                } else if c == "$", let next = peek(1), next == "{" || next == "(" || next == "_" || next.isLetter || next.isNumber || "?@*#$!-".contains(next) {
                    emit(.string, from: segmentStart)
                    readVariable()
                    segmentStart = i
                } else {
                    i = source.index(after: i)
                }
            }
            emit(.string, from: segmentStart)
        }

        /// `$name`, `${…}`, `$1`, `$?`, `$(…)` and `$((…))` inside words or strings.
        mutating func readVariable() {
            let start = i
            i = source.index(after: i)
            guard i < end else {
                emit(.plain, from: start)
                return
            }
            let c = source[i]
            if c == "{" || c == "(" {
                let open = c
                let close: Character = c == "{" ? "}" : ")"
                var depth = 0
                while i < end {
                    if source[i] == open { depth += 1 }
                    if source[i] == close {
                        depth -= 1
                        if depth == 0 {
                            i = source.index(after: i)
                            break
                        }
                    }
                    i = source.index(after: i)
                }
            } else if c.isNumber || "?@*#$!-".contains(c) {
                i = source.index(after: i)
            } else if c == "_" || c.isLetter {
                while i < end, source[i] == "_" || source[i].isLetter || source[i].isNumber {
                    i = source.index(after: i)
                }
            } else {
                emit(.plain, from: start)
                return
            }
            emit(.variable, from: start)
        }

        mutating func readWord() {
            let start = i
            while i < end {
                let c = source[i]
                if Self.isWordBreak(c) || c == "$" { break }
                if c == "\\" {
                    i = source.index(after: i)
                    if i < end, source[i] != "\n" { i = source.index(after: i) }
                    continue
                }
                if c == "=" && expectCommand && afterWrapper == nil && isAssignmentName(start..<i) {
                    // NAME=value at command position: highlight NAME as a variable.
                    tokens.append(ShellToken(.variable, start..<i))
                    let eq = i
                    i = source.index(after: i)
                    tokens.append(ShellToken(.operator, eq..<i))
                    readAssignmentValue()
                    return
                }
                i = source.index(after: i)
            }
            let word = String(source[start..<i])
            classify(word, from: start)
        }

        func isAssignmentName(_ r: Range<String.Index>) -> Bool {
            let name = source[r]
            guard let first = name.first, first == "_" || first.isLetter else { return false }
            return name.allSatisfy { $0 == "_" || $0.isLetter || $0.isNumber }
        }

        mutating func readAssignmentValue() {
            while i < end, !source[i].isWhitespace, !Self.operatorChars.contains(source[i]) {
                let c = source[i]
                if c == "'" { readSingleQuoted() }
                else if c == "\"" { readDoubleQuoted() }
                else if c == "$" { readVariable() }
                else {
                    let start = i
                    while i < end, !source[i].isWhitespace, !Self.operatorChars.contains(source[i]),
                          source[i] != "'", source[i] != "\"", source[i] != "$" {
                        i = source.index(after: i)
                    }
                    emit(.plain, from: start)
                }
            }
            // An assignment keeps the next word in command position (`LANG=C sort`).
        }

        mutating func classify(_ word: String, from start: String.Index) {
            if skipNextWordAsValue {
                skipNextWordAsValue = false
                emit(.plain, from: start)
                return
            }
            if forLoopVariable {
                forLoopVariable = false
                emit(.variable, from: start)
                return
            }
            if expectCommand {
                if ShellHighlighter.keywords.contains(word) {
                    emit(.keyword, from: start)
                    if word == "case" { caseDepth += 1; expectCommand = false }
                    else if word == "esac" { caseDepth = max(0, caseDepth - 1); expectCommand = false }
                    else if word == "for" || word == "select" { forLoopVariable = true; expectCommand = false }
                    else if word == "function" { expectCommand = false }
                    else { expectCommand = ShellHighlighter.commandIntroducingKeywords.contains(word) }
                    return
                }
                if let wrapper = afterWrapper, word.hasPrefix("-") {
                    emit(.flag, from: start)
                    if wrapper == "sudo", ShellHighlighter.sudoOptionsWithValue.contains(word) { skipNextWordAsValue = true }
                    return
                }
                emit(.command, from: start)
                if ShellHighlighter.wrapperCommands.contains(word) {
                    afterWrapper = word
                } else {
                    afterWrapper = nil
                    expectCommand = false
                }
                return
            }
            if word == "in" && caseDepth > 0 {
                emit(.keyword, from: start)
                return
            }
            if word == "in" || word == "do" {
                emit(.keyword, from: start)
                if word == "do" { expectCommand = true }
                return
            }
            if word.count > 1, word.hasPrefix("-") {
                emit(.flag, from: start)
            } else {
                emit(.plain, from: start)
            }
        }
    }
}
