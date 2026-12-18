import AppKit
import ContainerKit
import DesignSystem
import SwiftUI

/// Docker check with friendly copy and a Retry action (docs/DESIGN.md §6.3). Never just an error.
struct DockerCheckStep: View {
    @Environment(AppModel.self) private var model
    let title: String
    var onBack: (() -> Void)?
    let onContinue: () -> Void
    @State private var showDetails = false

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.l) {
            Text(title).font(.largeTitle.bold())

            VStack(alignment: .leading, spacing: Spacing.m) {
                CheckRow(state: cliState, title: "Docker command", detail: cliDetail)
                CheckRow(state: engineState, title: "Docker engine", detail: engineDetail)
                CheckRow(state: imageState, title: "Course image", detail: imageDetail)
            }
            .padding(Spacing.m)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Surface.raised, in: .rect(cornerRadius: Radius.l))
            .overlay(RoundedRectangle(cornerRadius: Radius.l).stroke(Stroke.hairline, lineWidth: StrokeWidth.hairline))

            if let help = helpText {
                Text(help)
                    .font(TypeScale.prose)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: Spacing.s) {
                if case .notInstalled = model.engine {
                    Link("Get Docker Desktop", destination: URL(string: "https://docs.docker.com/desktop/setup/install/mac-install/")!)
                }
                if showsOpenDocker {
                    Button("Open Docker Desktop") {
                        NSWorkspace.shared.openApplication(at: Self.dockerDesktop, configuration: .init())
                    }
                }
                Button {
                    Task { await model.refreshEngine() }
                } label: {
                    if model.isCheckingEngine { ProgressView().controlSize(.small) } else { Text("Retry") }
                }
                .keyboardShortcut("r", modifiers: .command)
                .disabled(model.isCheckingEngine)
            }

            if case .daemonUnavailable(.other(let message)) = model.engine {
                DisclosureGroup("Technical details", isExpanded: $showDetails) {
                    Text(message).font(TypeScale.code).textSelection(.enabled)
                }
            }

            Divider().padding(.vertical, Spacing.xs)
            HStack {
                if let onBack { Button("Back", action: onBack).keyboardShortcut(.cancelAction) }
                Spacer()
                Button("Continue", action: onContinue)
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!model.engineIsReady)
            }
        }
    }

    static let dockerDesktop = URL(filePath: "/Applications/Docker.app")
    var showsOpenDocker: Bool {
        if case .daemonUnavailable = model.engine { return FileManager.default.fileExists(atPath: Self.dockerDesktop.path) }
        return false
    }

    var cliState: CheckRow.State {
        switch model.engine {
        case .none: .checking
        case .notInstalled: .problem
        default: .ok
        }
    }

    var cliDetail: String {
        if case .ready(_, let docker) = model.engine { return docker.path }
        if case .notInstalled = model.engine { return "Not found" }
        return model.engine == nil ? "Checking…" : "Found"
    }

    var engineState: CheckRow.State {
        switch model.engine {
        case .none: .checking
        case .ready: .ok
        default: .problem
        }
    }

    var engineDetail: String {
        switch model.engine {
        case .ready(let version, _): "Running, version \(version)"
        case .daemonUnavailable: "Not reachable"
        case .notInstalled: "Needs Docker"
        case .none: "Checking…"
        }
    }

    var imageState: CheckRow.State {
        guard model.engineIsReady else { return .waiting }
        return model.imageStatus == .ready ? .ok : .waiting
    }

    var imageDetail: String {
        switch model.imageStatus {
        case .ready: "Built and ready"
        case .outdated: "An update is available; it's built in the next step"
        default: "Built in the next step"
        }
    }

    var helpText: String? {
        switch model.engine {
        case .notInstalled:
            "Linux Course runs its lessons in Docker. Install Docker Desktop, or another Docker engine, then click Retry."
        case .daemonUnavailable(.notRunning):
            "Docker isn't running yet. Open Docker Desktop and wait until it says the engine is running, then click Retry."
        case .daemonUnavailable(.permissionDenied):
            "Docker is running but didn't let Linux Course connect. Restarting Docker Desktop usually fixes this; then click Retry."
        case .daemonUnavailable(.other):
            "Docker answered in an unexpected way. Make sure Docker Desktop is running and up to date, then click Retry."
        default:
            nil
        }
    }
}

struct CheckRow: View {
    enum State { case checking, ok, problem, waiting }
    let state: State
    let title: String
    let detail: String

    var body: some View {
        HStack(spacing: Spacing.s) {
            Group {
                switch state {
                case .checking: ProgressView().controlSize(.small)
                case .ok: Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                case .problem: Image(systemName: "exclamationmark.circle.fill").foregroundStyle(.orange)
                case .waiting: Image(systemName: "circle.dashed").foregroundStyle(.secondary)
                }
            }
            .frame(width: Spacing.l)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(title).font(TypeScale.ui.bold())
                Text(detail).font(TypeScale.meta).foregroundStyle(.secondary).textSelection(.enabled)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(stateDescription)
    }

    var stateDescription: String {
        switch state {
        case .checking: "Checking"
        case .ok: "Ready"
        case .problem: "Needs attention"
        case .waiting: "Waiting"
        }
    }
}
