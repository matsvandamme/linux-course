import ContainerKit
import DesignSystem
import SwiftUI

/// Later launches when Docker or the image isn't ready: the setup screen, never a crash.
struct SetupView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack {
            if model.engineIsReady && model.imageStatus != .ready {
                BuildStep()
            } else {
                DockerCheckStep(title: "Your Linux environment is offline", onContinue: {
                    if model.imageStatus == .ready { model.finishSetup() } else { model.buildImage() }
                })
            }
        }
        .frame(maxWidth: Layout.onboardingWidth)
        .padding(Spacing.xxl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task { if model.engine == nil { await model.refreshEngine() } }
    }
}
