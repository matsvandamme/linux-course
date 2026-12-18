import ContainerKit
import DesignSystem
import SwiftTerm
import SwiftUI

/// The terminal with its status bar and designed offline/starting/ended states (docs/DESIGN.md §3.5).
struct TerminalPane: View {
    @Environment(AppModel.self) private var model
    let tint: LevelTone

    var body: some View {
        VStack(spacing: 0) {
            ContainerStatusBar()
            Divider()
            ZStack {
                Surface.terminal
                TerminalRepresentable(controller: model.terminal, caret: tint)
                    .padding(Layout.terminalInset)
                    .opacity(model.containerState == .ready ? 1 : 0)
                overlay
            }
        }
        .background(Surface.terminal)
    }

    @ViewBuilder private var overlay: some View {
        switch model.containerState {
        case .ready:
            if model.terminal.session == .ended {
                VStack {
                    Spacer()
                    Button("Session Ended — Reconnect", systemImage: "arrow.clockwise") { model.reconnectTerminal() }
                        .buttonStyle(.adaptiveGlass)
                        .keyboardShortcut(.defaultAction)
                        .padding(Spacing.l)
                }
            }
        case .starting:
            ProgressView("Starting your Linux environment…")
        case .stopped:
            ContentUnavailableView {
                Label("Terminal is offline", systemImage: "terminal")
            } description: {
                Text("Start your Linux environment to use the terminal and check exercises.")
            } actions: {
                Button("Start Environment") { Task { await model.startEnvironment() } }
                    .buttonStyle(.borderedProminent)
            }
        case .unavailable:
            ContentUnavailableView {
                Label("Docker isn't reachable", systemImage: "bolt.horizontal.circle")
            } description: {
                Text("Make sure Docker Desktop is running, then try again.")
            } actions: {
                Button("Try Again") { Task { await model.startEnvironment() } }
            }
        }
    }
}

/// A slim bar showing the container state as a dot plus a label (never colour alone).
struct ContainerStatusBar: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: Spacing.xs) {
            Image(systemName: symbol)
                .foregroundStyle(color)
                .symbolEffect(.pulse, isActive: model.containerState == .starting && !reduceMotion)
                .imageScale(.small)
                .accessibilityHidden(true)
            Text(label).font(TypeScale.meta.bold())
            Text("learner@linuxcourse").font(TypeScale.meta).foregroundStyle(.secondary)
            if let hint = model.terminal.transientHint {
                Text("· \(hint)").font(TypeScale.meta).foregroundStyle(.secondary)
                    .task(id: hint) {
                        try? await Task.sleep(for: .seconds(3))
                        model.terminal.transientHint = nil
                    }
            }
            Spacer()
            if model.containerState == .ready {
                Button("Reconnect", systemImage: "arrow.clockwise") { model.reconnectTerminal() }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .help("Start a new terminal session")
            }
        }
        .padding(.horizontal, Spacing.s)
        .frame(height: Layout.statusBarHeight)
        .background(Surface.terminal)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Linux environment: \(label)")
    }

    var label: String {
        switch model.containerState {
        case .ready: "Ready"
        case .starting: "Starting"
        case .stopped: "Stopped"
        case .unavailable: "Unavailable"
        }
    }

    var symbol: String {
        switch model.containerState {
        case .ready: "circle.fill"
        case .starting: "circle.dotted"
        case .stopped: "circle"
        case .unavailable: "exclamationmark.circle.fill"
        }
    }

    var color: SwiftUI.Color {
        switch model.containerState {
        case .ready: StatusTone.ready
        case .starting: StatusTone.starting
        case .stopped: StatusTone.stopped
        case .unavailable: StatusTone.unavailable
        }
    }
}

/// Hosts SwiftTerm's view; re-applies the theme when appearance or contrast changes.
struct TerminalRepresentable: NSViewRepresentable {
    let controller: TerminalController
    let caret: LevelTone
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    func makeNSView(context: Context) -> LocalProcessTerminalView {
        controller.view
    }

    func updateNSView(_ view: LocalProcessTerminalView, context: Context) {
        _ = (colorScheme, contrast)  // Read so SwiftUI calls this again when they change.
        controller.applyTheme()
        view.effectiveAppearance.performAsCurrentDrawingAppearance {
            controller.setCaretColor(NSColor(caret.accent))
        }
    }
}
