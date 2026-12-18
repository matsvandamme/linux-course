import Foundation

/// Parses the lesson Markdown subset into blocks. Unsupported constructs are reported as issues.
public struct MarkdownBlockParser: Sendable {
    public init() {}

    public struct Result: Sendable, Equatable {
        public var blocks: [MarkdownBlock]
        public var issues: [MarkdownIssue]
    }

    public func parse(_ source: String) -> Result {
        let lines = source.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        var state = State(lines: lines, lineOffset: 0)
        let blocks = state.parseBlocks()
        return Result(blocks: blocks, issues: state.issues)
    }

    private struct State {
        var lines: [String]
        var lineOffset: Int
        var index = 0
        var issues: [MarkdownIssue] = []

        init(lines: [String], lineOffset: Int) {
            self.lines = lines
            self.lineOffset = lineOffset
        }

        mutating func issue(_ message: String, at line: Int? = nil) {
            issues.append(MarkdownIssue(line: (line ?? index) + lineOffset + 1, message: message))
        }

        static func isBlank(_ line: String) -> Bool { line.trimmingCharacters(in: .whitespaces).isEmpty }

        static func fence(_ line: String) -> (marker: String, info: String)? {
            let trimmed = line.drop(while: { $0 == " " })
            guard line.count - trimmed.count <= 3 else { return nil }
            for marker in ["```", "~~~"] where trimmed.hasPrefix(marker) {
                let run = trimmed.prefix(while: { $0 == marker.first })
                return (String(run), String(trimmed.dropFirst(run.count)).trimmingCharacters(in: .whitespaces))
            }
            return nil
        }

        static func heading(_ line: String) -> (Int, String)? {
            let hashes = line.prefix(while: { $0 == "#" })
            guard !hashes.isEmpty, hashes.count <= 6 else { return nil }
            let rest = line.dropFirst(hashes.count)
            guard rest.isEmpty || rest.first == " " else { return nil }
            return (hashes.count, rest.trimmingCharacters(in: .whitespaces))
        }

        static func isRule(_ line: String) -> Bool {
            let compact = line.filter { !$0.isWhitespace }
            return compact.count >= 3 && (Set(compact) == ["-"] || Set(compact) == ["*"] || Set(compact) == ["_"])
        }

        static func exerciseDirective(_ line: String) -> String? {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard trimmed.hasPrefix("::exercise["), trimmed.hasSuffix("]") else { return nil }
            return String(trimmed.dropFirst("::exercise[".count).dropLast())
        }

        /// Returns (indent, ordered, number, text) for a list item line.
        static func listItem(_ line: String) -> (indent: Int, ordered: Bool, number: Int, text: String)? {
            let indent = line.prefix(while: { $0 == " " }).count
            let rest = line.dropFirst(indent)
            if let marker = rest.first, "-*+".contains(marker), rest.dropFirst().first == " " {
                return (indent, false, 0, String(rest.dropFirst(2)))
            }
            let digits = rest.prefix(while: \.isNumber)
            if !digits.isEmpty, digits.count <= 9 {
                let after = rest.dropFirst(digits.count)
                if after.hasPrefix(". ") || after.hasPrefix(") ") {
                    return (indent, true, Int(digits) ?? 1, String(after.dropFirst(2)))
                }
            }
            return nil
        }

        static func isTableRow(_ line: String) -> Bool {
            let t = line.trimmingCharacters(in: .whitespaces)
            return t.hasPrefix("|") && t.hasSuffix("|") && t.count >= 2
        }

        static func tableCells(_ line: String) -> [String] {
            var t = line.trimmingCharacters(in: .whitespaces)
            t.removeFirst()
            t.removeLast()
            var cells: [String] = []
            var current = ""
            var inCode = false
            var previous: Character?
            for ch in t {
                if ch == "`" { inCode.toggle() }
                if ch == "|" && !inCode && previous != "\\" {
                    cells.append(current.trimmingCharacters(in: .whitespaces))
                    current = ""
                } else {
                    current.append(ch)
                }
                previous = ch
            }
            cells.append(current.trimmingCharacters(in: .whitespaces))
            return cells.map { $0.replacingOccurrences(of: "\\|", with: "|") }
        }

        static func alignment(_ cell: String) -> MarkdownTable.Alignment? {
            let c = cell.trimmingCharacters(in: .whitespaces)
            guard !c.isEmpty, c.allSatisfy({ "-:".contains($0) }), c.contains("-") else { return nil }
            switch (c.hasPrefix(":"), c.hasSuffix(":")) {
            case (true, true): return .center
            case (false, true): return .trailing
            default: return .leading
            }
        }

        mutating func parseBlocks() -> [MarkdownBlock] {
            var blocks: [MarkdownBlock] = []
            while index < lines.count {
                let line = lines[index]
                if Self.isBlank(line) {
                    index += 1
                } else if let fence = Self.fence(line) {
                    blocks.append(parseFence(fence))
                } else if let (level, text) = Self.heading(line) {
                    if level > 4 { issue("headings deeper than #### are not supported") }
                    blocks.append(.heading(level: level, text: text))
                    index += 1
                } else if Self.isRule(line) && Self.listItem(line) == nil {
                    blocks.append(.rule)
                    index += 1
                } else if let id = Self.exerciseDirective(line) {
                    blocks.append(.exercise(id: id))
                    index += 1
                } else if line.hasPrefix(">") {
                    blocks.append(parseQuote())
                } else if Self.listItem(line) != nil {
                    blocks.append(.list(parseList(indent: Self.listItem(line)!.indent)))
                } else if Self.isTableRow(line) {
                    if let table = parseTable() { blocks.append(.table(table)) }
                } else {
                    blocks.append(parseParagraph())
                }
            }
            return blocks
        }

        mutating func parseFence(_ fence: (marker: String, info: String)) -> MarkdownBlock {
            let start = index
            index += 1
            var body: [String] = []
            var closed = false
            while index < lines.count {
                let line = lines[index]
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if trimmed.hasPrefix(fence.marker), trimmed.allSatisfy({ $0 == fence.marker.first }) {
                    closed = true
                    index += 1
                    break
                }
                body.append(line)
                index += 1
            }
            if !closed { issue("unclosed code fence", at: start) }
            return .code(CodeBlock(infoString: fence.info, content: body.joined(separator: "\n")))
        }

        mutating func parseQuote() -> MarkdownBlock {
            let start = index
            var inner: [String] = []
            while index < lines.count, lines[index].hasPrefix(">") {
                var line = String(lines[index].dropFirst())
                if line.hasPrefix(" ") { line.removeFirst() }
                inner.append(line)
                index += 1
            }
            var kind: CalloutKind?
            if let first = inner.first?.trimmingCharacters(in: .whitespaces),
               first.hasPrefix("[!"), first.hasSuffix("]") {
                let name = String(first.dropFirst(2).dropLast()).uppercased()
                if let k = CalloutKind(rawValue: name) {
                    kind = k
                    inner.removeFirst()
                } else {
                    issue("unknown callout type [!\(name)]", at: start)
                }
            }
            var nested = State(lines: inner, lineOffset: lineOffset + start)
            let blocks = nested.parseBlocks()
            issues += nested.issues
            if let kind { return .callout(kind, blocks) }
            return .quote(blocks)
        }

        mutating func parseList(indent: Int) -> MarkdownList {
            var items: [MarkdownListItem] = []
            var ordered = false
            var start = 1
            while index < lines.count {
                let line = lines[index]
                if Self.isBlank(line) {
                    // A blank line ends the list unless the next line continues it at this indent or deeper.
                    if let next = lines[safe: index + 1], let item = Self.listItem(next), item.indent >= indent {
                        index += 1
                        continue
                    }
                    break
                }
                guard let item = Self.listItem(line) else {
                    // Lazy continuation of the previous item's text.
                    let continuation = line.trimmingCharacters(in: .whitespaces)
                    if !items.isEmpty, line.hasPrefix(" ") || !Self.startsBlock(line) {
                        items[items.count - 1].text += " " + continuation
                        index += 1
                        continue
                    }
                    break
                }
                if item.indent < indent { break }
                if item.indent > indent {
                    guard !items.isEmpty else { break }
                    if depth(of: item.indent) > 2 { issue("lists nested more than two levels are not supported") }
                    items[items.count - 1].children = parseList(indent: item.indent)
                    continue
                }
                if items.isEmpty {
                    ordered = item.ordered
                    start = item.number
                } else if item.ordered != ordered {
                    break
                }
                items.append(MarkdownListItem(text: item.text))
                index += 1
            }
            return MarkdownList(ordered: ordered, start: start, items: items)
        }

        func depth(of indent: Int) -> Int { indent / 2 + 1 }

        static func startsBlock(_ line: String) -> Bool {
            heading(line) != nil || fence(line) != nil || line.hasPrefix(">") || listItem(line) != nil
                || isTableRow(line) || exerciseDirective(line) != nil
        }

        mutating func parseTable() -> MarkdownTable? {
            let start = index
            let header = Self.tableCells(lines[index])
            guard let separatorLine = lines[safe: index + 1], Self.isTableRow(separatorLine) else {
                issue("table is missing its header separator row")
                index += 1
                return nil
            }
            let alignments = Self.tableCells(separatorLine).map(Self.alignment)
            guard alignments.allSatisfy({ $0 != nil }), alignments.count == header.count else {
                issue("malformed table separator row", at: start + 1)
                index += 2
                return nil
            }
            index += 2
            var rows: [[String]] = []
            while index < lines.count, Self.isTableRow(lines[index]) {
                var cells = Self.tableCells(lines[index])
                if cells.count != header.count {
                    issue("table row has \(cells.count) cells, expected \(header.count)")
                    cells = Array((cells + Array(repeating: "", count: header.count)).prefix(header.count))
                }
                rows.append(cells)
                index += 1
            }
            return MarkdownTable(header: header, alignments: alignments.compactMap { $0 }, rows: rows)
        }

        mutating func parseParagraph() -> MarkdownBlock {
            var text: [String] = []
            while index < lines.count {
                let line = lines[index]
                if Self.isBlank(line) || (!text.isEmpty && Self.startsBlock(line)) { break }
                if !text.isEmpty, Self.isRule(line) || line.allSatisfy({ $0 == "=" }) {
                    issue("setext headings are not supported; use # headings")
                    index += 1
                    break
                }
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if trimmed.hasPrefix("<") && trimmed.contains(">") {
                    issue("raw HTML is not supported")
                }
                if trimmed.contains("![") {
                    issue("images are not supported")
                }
                text.append(trimmed)
                index += 1
            }
            return .paragraph(text.joined(separator: " "))
        }
    }
}

extension Array {
    subscript(safe index: Int) -> Element? { indices.contains(index) ? self[index] : nil }
}
