import DesignSystem
import SwiftUI

/// Switches between onboarding, the setup screen and the course.
struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        @Bindable var model = model
        Group {
            if let error = model.contentError {
                ContentUnavailableView {
                    Label("Course content is missing", systemImage: "exclamationmark.triangle")
                } description: {
                    Text("The lessons bundled with the app couldn't be read. Reinstalling Linux Course should fix this.\n\(error)")
                }
            } else {
                switch model.phase {
                case .loading:
                    ProgressView("Opening Linux Course…")
                        .controlSize(.large)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                case .onboarding(let step):
                    OnboardingView(step: step)
                case .setup:
                    SetupView()
                case .main:
                    MainSplitView()
                }
            }
        }
        .background(Surface.window)
        .transition(.opacity)
        .motion(.standard, value: model.phase)
        .task { await model.bootstrap() }
        .alert("Something went wrong", isPresented: Binding(get: { model.alertMessage != nil }, set: { if !$0 { model.alertMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(model.alertMessage ?? "")
        }
    }
}
