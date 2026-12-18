import CourseKit
import DesignSystem
import SwiftUI

/// Bridges CourseKit's ShellHighlighter tokens to styled text using DesignSystem syntax roles.
enum CodeHighlighting {
    static func attributed(_ block: CodeBlock) -> AttributedString {
        var text = AttributedString(block.content)
        text.font = TypeScale.code
        text.foregroundColor = SyntaxRole.plain.color
        let mode: ShellHighlighter.Mode
        switch block.language {
        case .console: mode = .console
        case .shell: mode = .script
        case .text: return text
        }
        for token in ShellHighlighter.tokens(for: block.content, mode: mode) {
            guard let range = Range(token.range, in: text) else { continue }
            let role = role(for: token.kind)
            text[range].foregroundColor = role.color
            var font = TypeScale.code
            if role.isBold { font = font.bold() }
            if role.isItalic { font = font.italic() }
            text[range].font = font
        }
        return text
    }

    static func role(for kind: ShellToken.Kind) -> SyntaxRole {
        switch kind {
        case .prompt: .prompt
        case .command: .command
        case .keyword: .keyword
        case .flag: .flag
        case .string: .string
        case .variable: .variable
        case .comment: .comment
        case .operator: .operator
        case .output: .output
        case .plain: .plain
        }
    }
}
