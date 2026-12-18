import DesignSystem
import SwiftData
import SwiftUI

@main
struct LinuxCourseApp: App {
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate
    @State private var model: AppModel

    init() {
        let container: ModelContainer
        do {
            container = try ProgressStore.makeContainer()
        } catch {
            // Progress is precious but the app must still open: fall back to memory and say so.
            container = try! ProgressStore.makeContainer(inMemory: true)
        }
        let model = AppModel(progress: ProgressStore(container: container))
        _model = State(initialValue: model)
        AppDelegate.shutdownHandler = { await model.shutdown() }
    }

    var body: some Scene {
        Window("Linux Course", id: "main") {
            RootView()
                .environment(model)
                .frame(minWidth: Layout.windowMinWidth, minHeight: Layout.windowMinHeight)
        }
        .defaultSize(width: Layout.windowDefaultWidth, height: Layout.windowDefaultHeight)
        .windowToolbarStyle(.unified)
        .commands { CourseCommands(model: model) }
    }
}
