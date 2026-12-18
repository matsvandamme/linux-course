import DesignSystem
import Foundation
import SwiftUI

/// Renders inline Markdown (emphasis, `code`, links) for prose. Block structure is handled by
/// CourseKit's parser, so only inline syntax is interpreted here.
enum InlineMarkdown {
    static func attributed(_ source: String, codeFont: Font = TypeScale.inlineCode) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        var text = (try? AttributedString(markdown: source, options: options)) ?? AttributedString(source)
        for run in text.runs where run.inlinePresentationIntent?.contains(.code) == true {
            text[run.range].font = codeFont
            text[run.range].backgroundColor = Surface.inlineCode
        }
        return text
    }
}
