import ContainerKit
import DesignSystem
import SwiftUI

/// Builds the course image with determinate progress and a Retry path (docs/DESIGN.md §6.3).
struct BuildStep: View {
    @Environment(AppModel.self) private var model
    var onBack: (() -> Void)?
    @State private var showLog = false

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.l) {
            Text("Build your Linux environment").font(.largeTitle.bold())

            switch model.buildState {
            case .idle:
                Text(model.imageStatus == .ready
                     ? "Your course image is already built."
                     : "Linux Course now builds its Ubuntu 24.04 image. This happens once and takes a few minutes, depending on your connection.")
                    .font(TypeScale.prose)
                    .fixedSize(horizontal: false, vertical: true)
            case .building(let progress):
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    ProgressView(value: progress.fraction) {
                        Text(progress.message).font(TypeScale.ui)
                    } currentValueLabel: {
                        Text(progress.totalSteps > 0 ? "Step \(progress.step) of \(progress.totalSteps)" : "Starting…")
                    }
                    Text("You can leave this window open and get a coffee.")
                        .font(TypeScale.meta).foregroundStyle(.secondary)
                }
            case .failed(let step, let details):
                Label {
                    Text("The build stopped at \(step). This is usually a brief network hiccup while downloading packages. Try again in a moment.")
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "wifi.exclamationmark").foregroundStyle(.secondary)
                }
                .font(TypeScale.prose)
                .padding(Spacing.m)
                .background(Surface.callout, in: .rect(cornerRadius: Radius.m))
                DisclosureGroup("Show details", isExpanded: $showLog) {
                    ScrollView {
                        Text(details).font(TypeScale.code).textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxHeight: Layout.logMaxHeight)
                }
            case .finished:
                Label("Your Linux environment is ready.", systemImage: "checkmark.circle.fill")
                    .font(TypeScale.prose)
                    .foregroundStyle(.green)
            }

            Divider().padding(.vertical, Spacing.xs)
            HStack {
                if let onBack, !isBuilding { Button("Back", action: onBack).keyboardShortcut(.cancelAction) }
                if isBuilding { Button("Cancel") { model.cancelBuild() }.keyboardShortcut(.cancelAction) }
                Spacer()
                primaryButton
            }
        }
    }

    var isBuilding: Bool {
        if case .building = model.buildState { return true }
        return false
    }

    @ViewBuilder var primaryButton: some View {
        switch model.buildState {
        case .finished:
            Button("Start Learning") { model.finishSetup() }
                .buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
        case .failed:
            Button("Retry") { model.buildImage() }
                .buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
        case .building:
            Button("Start Learning") {}.buttonStyle(.borderedProminent).disabled(true)
        case .idle:
            if model.imageStatus == .ready {
                Button("Start Learning") { model.finishSetup() }
                    .buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
            } else {
                Button("Build Image") { model.buildImage() }
                    .buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
            }
        }
    }
}
