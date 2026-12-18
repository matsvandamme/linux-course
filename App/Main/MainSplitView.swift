import CourseKit
import DesignSystem
import SwiftUI

/// The three-column window: levels and modules, the module's lessons, then the lesson itself.
struct MainSplitView: View {
    @Environment(AppModel.self) private var model
    @State private var columnVisibility = NavigationSplitViewVisibility.all

    var body: some View {
        @Bindable var model = model
        NavigationSplitView(columnVisibility: $columnVisibility) {
            SidebarView()
                .navigationSplitViewColumnWidth(min: Layout.sidebarWidth.min, ideal: Layout.sidebarWidth.ideal, max: Layout.sidebarWidth.max)
        } content: {
            Group {
                switch model.sidebarSelection {
                case .dashboard: UpNextList()
                case .module(let id):
                    if let module = model.course?.module(id: id) { LessonListView(module: module) } else { ChooseModuleView() }
                case .none: ChooseModuleView()
                }
            }
            .navigationSplitViewColumnWidth(min: Layout.contentWidth.min, ideal: Layout.contentWidth.ideal, max: Layout.contentWidth.max)
        } detail: {
            Group {
                if let lesson = model.selectedLesson {
                    LessonDetailView(lesson: lesson)
                } else if model.sidebarSelection == .dashboard {
                    DashboardView()
                } else {
                    PickLessonView()
                }
            }
        }
        .sheet(item: $model.pendingConsentLesson) { lesson in
            LabConsentSheet(lesson: lesson)
        }
        .confirmationDialog("Reset “\(model.selectedLesson?.title ?? "")”?", isPresented: $model.confirmResetLesson) {
            Button("Reset Lesson", role: .destructive) { Task { await model.resetLesson() } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Files in ~/lessons/\(model.selectedLesson?.manifest.slug ?? "") are deleted and the exercises are set up again. Your progress is kept.")
        }
        .sheet(isPresented: $model.confirmResetEverything) {
            ResetEverythingSheet()
        }
    }
}

/// Destructive confirmation with the "Also clear my progress" option (unticked by default).
struct ResetEverythingSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var clearProgress = false

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            Label("Reset everything?", systemImage: "arrow.counterclockwise.circle")
                .font(.title2.bold())
            Text("Your Linux environment and every file in it are deleted and recreated. Docker resources that Linux Course didn't create are never touched.")
                .font(TypeScale.prose)
                .fixedSize(horizontal: false, vertical: true)
            Toggle("Also clear my progress", isOn: $clearProgress)
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Reset Everything", role: .destructive) {
                    dismiss()
                    Task { await model.resetEverything(clearProgress: clearProgress) }
                }
            }
        }
        .padding(Spacing.xl)
        .frame(width: Layout.sheetWidth)
    }
}

struct ChooseModuleView: View {
    var body: some View {
        ContentUnavailableView("Choose a module", systemImage: "sidebar.left",
                               description: Text("Pick a module in the sidebar to see its lessons."))
    }
}

struct PickLessonView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ContentUnavailableView {
            Label("Pick a lesson", systemImage: "book")
        } description: {
            Text("Choose a lesson from the list, or carry on from where you stopped.")
        } actions: {
            if model.lessonToContinue != nil {
                Button("Continue Where You Left Off") { model.continueWhereLeftOff() }
            }
        }
    }
}
