import CourseKit
import DesignSystem
import SwiftUI

/// Renders one Markdown block of a lesson.
struct BlockView: View {
    let block: MarkdownBlock
    let lesson: Lesson

    var body: some View {
        switch block {
        case .heading(let level, let text):
            Text(InlineMarkdown.attributed(text, codeFont: TypeScale.heading(level: level).monospaced()))
                .font(TypeScale.heading(level: level))
                .padding(.top, level == 2 ? Spacing.l : Spacing.s)
                .accessibilityAddTraits(.isHeader)
                .accessibilityHeading(level == 2 ? .h2 : level == 3 ? .h3 : .h4)
        case .paragraph(let text):
            ProseText(text)
        case .list(let list):
            ListBlockView(list: list, depth: 0)
        case .quote(let blocks):
            HStack(alignment: .top, spacing: Spacing.s) {
                Rectangle().fill(.quaternary).frame(width: Spacing.xxs)
                VStack(alignment: .leading, spacing: Spacing.s) {
                    ForEach(Array(blocks.enumerated()), id: \.offset) { _, inner in BlockView(block: inner, lesson: lesson) }
                }
                .foregroundStyle(.secondary)
            }
        case .callout(let kind, let blocks):
            CalloutView(kind: kind, blocks: blocks, lesson: lesson)
        case .code(let code):
            CodeBlockView(block: code)
        case .table(let table):
            TableBlockView(table: table)
        case .rule:
            Divider().padding(.vertical, Spacing.s)
        case .exercise(let id):
            if let exercise = lesson.exercises.first(where: { $0.id == id }) {
                ExerciseCardView(exercise: exercise, lesson: lesson,
                                 number: (lesson.exercises.firstIndex(of: exercise) ?? 0) + 1)
                    .id(exercise.id)
            }
        }
    }
}

/// Body text: the prose text style with ~1.4 line height.
struct ProseText: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(InlineMarkdown.attributed(text))
            .font(TypeScale.prose)
            .lineSpacing(TypeScale.proseLineSpacing)
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct ListBlockView: View {
    let list: MarkdownList
    let depth: Int

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            ForEach(Array(list.items.enumerated()), id: \.offset) { index, item in
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
                        Text(list.ordered ? "\(list.start + index)." : (depth == 0 ? "•" : "◦"))
                            .font(TypeScale.prose)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                            .accessibilityHidden(true)
                        ProseText(item.text)
                    }
                    if let children = item.children {
                        ListBlockView(list: children, depth: depth + 1)
                            .padding(.leading, Spacing.l)
                    }
                }
            }
        }
    }
}

struct CalloutView: View {
    let kind: CalloutKind
    let blocks: [MarkdownBlock]
    let lesson: Lesson

    var symbol: String {
        switch kind {
        case .note: "info.circle"
        case .tip: "lightbulb"
        case .warning: "exclamationmark.triangle"
        case .limitation: "shippingbox"
        }
    }

    var title: String {
        switch kind {
        case .note: "Note"
        case .tip: "Tip"
        case .warning: "Careful"
        case .limitation: "What this environment can't show"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Label(title, systemImage: symbol)
                .font(TypeScale.ui.bold())
                .foregroundStyle(kind == .warning ? AnyShapeStyle(.orange) : AnyShapeStyle(.secondary))
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, inner in BlockView(block: inner, lesson: lesson) }
        }
        .padding(Spacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Surface.callout, in: .rect(cornerRadius: Radius.m))
        .accessibilityElement(children: .contain)
    }
}

struct TableBlockView: View {
    let table: MarkdownTable

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: Spacing.m, verticalSpacing: Spacing.xs) {
            GridRow {
                ForEach(Array(table.header.enumerated()), id: \.offset) { _, cell in
                    Text(InlineMarkdown.attributed(cell)).font(TypeScale.ui.bold())
                }
            }
            Divider().gridCellUnsizedAxes(.horizontal)
            ForEach(Array(table.rows.enumerated()), id: \.offset) { _, row in
                GridRow {
                    ForEach(Array(row.enumerated()), id: \.offset) { _, cell in
                        Text(InlineMarkdown.attributed(cell, codeFont: TypeScale.code))
                            .font(TypeScale.ui)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .padding(Spacing.m)
        .background(Surface.raised, in: .rect(cornerRadius: Radius.m))
        .overlay(RoundedRectangle(cornerRadius: Radius.m).stroke(Stroke.hairline, lineWidth: StrokeWidth.hairline))
        .textSelection(.enabled)
    }
}
