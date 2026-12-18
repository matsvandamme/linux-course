import Foundation

/// A fenced code block. The info string's first word picks the language;
/// `key=value` words after it are attributes (`verify=output`, `exit=1`).
public struct CodeBlock: Sendable, Equatable {
    public enum Language: Sendable, Equatable {
        /// A terminal transcript: `$ ` lines are commands, everything else is real output.
        case console
        /// A script or shell snippet; every line is code.
        case shell
        /// Plain file contents; no highlighting, copy only.
        case text
    }

    public var language: Language
    public var infoString: String
    public var attributes: [String: String]
    public var content: String

    public init(infoString: String, content: String) {
        let words = infoString.split(whereSeparator: \.isWhitespace).map(String.init)
        self.infoString = infoString
        self.content = content
        switch words.first?.lowercased() {
        case "console": language = .console
        case "bash", "sh", "shell": language = .shell
        default: language = .text
        }
        var attributes: [String: String] = [:]
        for word in words.dropFirst() {
            let pair = word.split(separator: "=", maxSplits: 1)
            if pair.count == 2 { attributes[String(pair[0])] = String(pair[1]) }
        }
        self.attributes = attributes
    }

    /// Whether `verify-content` must compare the transcript's output exactly.
    public var verifiesOutput: Bool { attributes["verify"] == "output" }

    /// Exit status the transcript's last command is expected to return (default 0).
    public var expectedFinalExitStatus: Int { attributes["exit"].flatMap(Int.init) ?? 0 }

    /// The parsed transcript for console blocks; `nil` otherwise.
    public var transcript: ConsoleTranscript? {
        language == .console ? ConsoleTranscript(content) : nil
    }

    /// What "Copy" and "Run in terminal" place on the clipboard or command line.
    public var runnableText: String {
        switch language {
        case .console: transcript?.steps.map(\.command).joined(separator: "\n") ?? ""
        case .shell, .text: content
        }
    }

    public var isRunnable: Bool { language != .text && !runnableText.isEmpty }
}

/// A console transcript split into commands and the output each produced.
public struct ConsoleTranscript: Sendable, Equatable {
    public struct Step: Sendable, Equatable {
        /// The command without its prompt; continuation lines are joined with newlines.
        public var command: String
        public var output: String
    }

    public static let prompt = "$ "

    public var steps: [Step]

    public init(_ text: String) {
        var steps: [Step] = []
        var commandLines: [String] = []
        var outputLines: [String] = []
        var continuing = false
        // Here-document delimiters still open for the current command (body lines belong to it).
        var pendingHeredocs: [(delimiter: String, stripTabs: Bool)] = []

        func flush() {
            guard !commandLines.isEmpty else { return }
            steps.append(Step(command: commandLines.joined(separator: "\n"), output: outputLines.joined(separator: "\n")))
            commandLines = []
            outputLines = []
        }

        for line in text.components(separatedBy: "\n") {
            if let heredoc = pendingHeredocs.first {
                commandLines.append(line)
                let candidate = heredoc.stripTabs ? String(line.drop(while: { $0 == "\t" })) : line
                if candidate == heredoc.delimiter { pendingHeredocs.removeFirst() }
            } else if continuing {
                commandLines.append(line)
                continuing = line.hasSuffix("\\")
                pendingHeredocs = Self.heredocDelimiters(in: line)
            } else if line.hasPrefix(Self.prompt) {
                flush()
                let command = String(line.dropFirst(Self.prompt.count))
                commandLines.append(command)
                continuing = command.hasSuffix("\\")
                pendingHeredocs = Self.heredocDelimiters(in: command)
            } else if !commandLines.isEmpty {
                outputLines.append(line)
            }
        }
        flush()
        self.steps = steps
    }

    /// The here-document delimiters a command line opens (`<<EOF`, `<<-'END'`), in order.
    /// Here-strings (`<<<`) and `<<` inside quotes are ignored.
    public static func heredocDelimiters(in line: String) -> [(delimiter: String, stripTabs: Bool)] {
        var result: [(String, Bool)] = []
        var quote: Character?
        var index = line.startIndex
        while index < line.endIndex {
            let c = line[index]
            if let q = quote {
                if c == q { quote = nil }
                index = line.index(after: index)
                continue
            }
            if c == "'" || c == "\"" { quote = c; index = line.index(after: index); continue }
            if c == "#" && (index == line.startIndex || line[line.index(before: index)].isWhitespace) { break }
            if line[index...].hasPrefix("<<<") { index = line.index(index, offsetBy: 3); continue }
            if line[index...].hasPrefix("<<") {
                var cursor = line.index(index, offsetBy: 2)
                var strip = false
                if cursor < line.endIndex, line[cursor] == "-" { strip = true; cursor = line.index(after: cursor) }
                while cursor < line.endIndex, line[cursor] == " " || line[cursor] == "\t" { cursor = line.index(after: cursor) }
                var word = ""
                while cursor < line.endIndex, !line[cursor].isWhitespace, !";|&<>()".contains(line[cursor]) {
                    if line[cursor] != "'" && line[cursor] != "\"" && line[cursor] != "\\" { word.append(line[cursor]) }
                    cursor = line.index(after: cursor)
                }
                if !word.isEmpty { result.append((word, strip)) }
                index = cursor
                continue
            }
            index = line.index(after: index)
        }
        return result
    }
}
