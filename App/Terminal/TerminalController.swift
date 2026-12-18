import AppKit
import ContainerKit
import DesignSystem
import Observation
import SwiftTerm

/// Owns the SwiftTerm view so the rest of the app can connect, type into and focus the terminal.
@Observable
final class TerminalController {
    enum Session: Equatable { case disconnected, running(container: String), ended }

    private(set) var session: Session = .disconnected
    /// Shown briefly in the status bar after "Run in terminal".
    var transientHint: String?

    @ObservationIgnored private(set) lazy var view: LocalProcessTerminalView = makeView()
    @ObservationIgnored private var delegateProxy: DelegateProxy?
    /// SwiftTerm ignores `startProcess` until the previous process has been reaped, so a session
    /// that replaces a running one starts from the old one's exit callback.
    @ObservationIgnored private var pendingLaunch: TerminalLaunch?
    /// Set between `terminate()` and the old process's exit callback, so that callback isn't
    /// mistaken for the session ending on its own.
    @ObservationIgnored private var awaitingExit = false

    private func makeView() -> LocalProcessTerminalView {
        let view = LocalProcessTerminalView(frame: .zero)
        let proxy = DelegateProxy(owner: self)
        delegateProxy = proxy
        view.processDelegate = proxy
        view.font = NSFont.monospacedSystemFont(ofSize: TypeScale.terminalPointSize, weight: .regular)
        view.optionAsMetaKey = true
        view.setAccessibilityLabel("Linux terminal")
        // Must not read `self.view` here: this runs while the lazy property is being initialised.
        Self.applyTheme(to: view)
        return view
    }

    /// Starts `docker exec -it … bash -l` in the given container, replacing any running session.
    func connect(_ launch: TerminalLaunch, container: String) {
        session = .running(container: container)
        if processIsActive {
            pendingLaunch = launch
            stopProcess()
        } else {
            start(launch)
        }
    }

    func disconnect() {
        pendingLaunch = nil
        if processIsActive { stopProcess() }
        session = .disconnected
    }

    /// True from launch until the exit callback has been delivered.
    private var processIsActive: Bool { view.process.running || view.process.windingDown }

    private func stopProcess() {
        awaitingExit = true
        view.terminate()
    }

    private func start(_ launch: TerminalLaunch) {
        let environment = launch.environment.map { "\($0.key)=\($0.value)" }.sorted()
        view.startProcess(executable: launch.executable.path, args: launch.arguments, environment: environment)
    }

    /// Re-resolves the theme colours for the view's current appearance (light/dark, contrast).
    func applyTheme() {
        Self.applyTheme(to: view)
    }

    private static func applyTheme(to view: LocalProcessTerminalView) {
        view.effectiveAppearance.performAsCurrentDrawingAppearance {
            view.nativeBackgroundColor = TerminalPalette.background
            view.nativeForegroundColor = TerminalPalette.foreground
            view.selectedTextBackgroundColor = TerminalPalette.selection
            view.installColors(TerminalPalette.ansi.map(terminalColor))
        }
    }

    func setCaretColor(_ color: NSColor) {
        view.caretColor = color
    }

    /// Inserts a command without running it (docs/ARCHITECTURE.md §10). Multi-line text is only
    /// sent inside a bracketed paste; returns false when that isn't possible.
    @discardableResult
    func insert(_ command: String) -> Bool {
        guard case .running = session else { return false }
        let text = command.trimmingCharacters(in: .newlines)
        if text.contains("\n") && !view.terminalStateSnapshot().bracketedPasteMode { return false }
        view.pasteText(text)
        focus()
        transientHint = "Press Return to run"
        return true
    }

    func focus() {
        view.window?.makeFirstResponder(view)
    }

    var isFocused: Bool { view.window?.firstResponder === view }

    func canInsert(_ command: String) -> Bool {
        guard case .running = session else { return false }
        return !command.contains("\n") || view.terminalStateSnapshot().bracketedPasteMode
    }

    fileprivate func processEnded() {
        if awaitingExit {
            awaitingExit = false
            if let launch = pendingLaunch {
                pendingLaunch = nil
                start(launch)
            }
            return
        }
        session = .ended
    }

    static func terminalColor(_ color: NSColor) -> SwiftTerm.Color {
        let rgb = color.usingColorSpace(.sRGB) ?? color
        func channel(_ value: CGFloat) -> UInt16 { UInt16(max(0, min(1, value)) * 65535) }
        return SwiftTerm.Color(red: channel(rgb.redComponent), green: channel(rgb.greenComponent), blue: channel(rgb.blueComponent))
    }

    /// SwiftTerm's delegate protocol is @MainActor; this keeps TerminalController free of its other callbacks.
    private final class DelegateProxy: LocalProcessTerminalViewDelegate {
        weak var owner: TerminalController?
        init(owner: TerminalController) { self.owner = owner }

        func sizeChanged(source: LocalProcessTerminalView, newCols: Int, newRows: Int) {}
        func setTerminalTitle(source: LocalProcessTerminalView, title: String) {}
        func hostCurrentDirectoryUpdate(source: TerminalView, directory: String?) {}
        func processTerminated(source: TerminalView, exitCode: Int32?) { owner?.processEnded() }
        func processFailedToStart(source: TerminalView, error: LocalProcessError) { owner?.processEnded() }
    }
}
