import Foundation

/// The block-level subset of Markdown that lessons may use (ARCHITECTURE.md §9.3).
/// Inline formatting stays as raw Markdown text and is rendered by the app.
public enum MarkdownBlock: Sendable, Equatable {
    case heading(level: Int, text: String)
    case paragraph(String)
    case list(MarkdownList)
    case quote([MarkdownBlock])
    case callout(CalloutKind, [MarkdownBlock])
    case code(CodeBlock)
    case table(MarkdownTable)
    case rule
    case exercise(id: String)
}

public enum CalloutKind: String, Sendable, CaseIterable {
    case note = "NOTE"
    case tip = "TIP"
    case warning = "WARNING"
    case limitation = "LIMITATION"
}

public struct MarkdownList: Sendable, Equatable {
    public var ordered: Bool
    public var start: Int
    public var items: [MarkdownListItem]
}

public struct MarkdownListItem: Sendable, Equatable {
    public var text: String
    public var children: MarkdownList?

    public init(text: String, children: MarkdownList? = nil) {
        self.text = text
        self.children = children
    }
}

public struct MarkdownTable: Sendable, Equatable {
    public enum Alignment: Sendable, Equatable { case leading, center, trailing }
    public var header: [String]
    public var alignments: [Alignment]
    public var rows: [[String]]
}

/// A construct outside the supported subset, reported instead of being silently mis-rendered.
public struct MarkdownIssue: Sendable, Equatable, CustomStringConvertible {
    public var line: Int
    public var message: String
    public var description: String { "line \(line): \(message)" }
}
