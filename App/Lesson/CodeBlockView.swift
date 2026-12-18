import AppKit
import CourseKit
import DesignSystem
import SwiftUI

/// A highlighted code block with Copy and "Run in terminal" (docs/DESIGN.md §3.1).
/// Run inserts the command without pressing Return.
struct CodeBlockView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let block: CodeBlock
    @State private var copied = false
    @State private var runRefused = false

    var languageLabel: String {
        switch block.language {
        case .console: "Terminal"
        case .shell: "Shell"
        case .text: "Text"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            HStack(spacing: Spacing.xs) {
                Text(languageLabel)
                    .font(TypeScale.metaSmall)
                    .foregroundStyle(.secondary)
                Spacer()
                GlassEffectContainer(spacing: Spacing.xs) {
                    HStack(spacing: Spacing.xs) {
                        Button(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc", action: copy)
                            .accessibilityLabel(block.language == .console ? "Copy command" : "Copy code")
                        if block.isRunnable {
                            Button("Run", systemImage: "play", action: run)
                                .accessibilityLabel("Paste command into terminal")
                                .help(model.terminal.canInsert(block.runnableText)
                                      ? "Type this into the terminal without running it (⌃↩)"
                                      : "Start the environment first, or copy the command")
                                .disabled(!model.terminal.canInsert(block.runnableText))
                        }
                    }
                    .buttonStyle(.adaptiveGlass)
                    .controlSize(.small)
                    .labelStyle(.titleAndIcon)
                }
            }
            ScrollView(.horizontal) {
                Text(CodeHighlighting.attributed(block))
                    .textSelection(.enabled)
                    .fixedSize()
                    .padding(.bottom, Spacing.xxs)
            }
            .scrollIndicators(.automatic)
        }
        .padding(Spacing.s)
        .background(Surface.raised, in: .rect(cornerRadius: Radius.m))
        .overlay(RoundedRectangle(cornerRadius: Radius.m).stroke(Stroke.hairline, lineWidth: StrokeWidth.hairline))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(accessibilityTitle)
        .focusable()
        .onKeyPress(.return, phases: .down) { press in
            guard press.modifiers.contains(.control), block.isRunnable else { return .ignored }
            run()
            return .handled
        }
        .contextMenu {
            Button("Copy", action: copy)
            if block.isRunnable { Button("Run in Terminal", action: run) }
        }
        .alert("This command has several lines", isPresented: $runRefused) {
            Button("Copy Instead", action: copy)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Your shell isn't accepting multi-line pastes right now, so it can't be inserted safely. Copy it and paste it yourself.")
        }
    }

    var accessibilityTitle: String {
        let count = block.transcript?.steps.count ?? 0
        return block.language == .console ? "Code, terminal, \(count) command\(count == 1 ? "" : "s")" : "Code, \(languageLabel)"
    }

    private func copy() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(block.language == .text ? block.content : block.runnableText, forType: .string)
        withMotion(.quick, reduceMotion: reduceMotion) { copied = true }
        AccessibilityNotification.Announcement("Copied").post()
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            withMotion(.quick, reduceMotion: reduceMotion) { copied = false }
        }
    }

    private func run() {
        if !model.runInTerminal(block.runnableText) && block.runnableText.contains("\n") {
            runRefused = true
        }
    }
}
