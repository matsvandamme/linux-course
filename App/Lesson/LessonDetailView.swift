import ContainerKit
import CourseKit
import DesignSystem
import SwiftUI

/// Reading on the left, terminal on the right, in a resizable split (docs/DESIGN.md §6.1).
struct LessonDetailView: View {
    @Environment(AppModel.self) private var model
    let lesson: Lesson

    var body: some View {
        HSplitView {
            LessonReadingView(lesson: lesson)
                .frame(minWidth: Layout.readingMinWidth, idealWidth: Layout.readingIdealWidth, maxWidth: .infinity)
            TerminalPane(tint: lesson.level.tone)
                .frame(minWidth: Layout.terminalMinWidth, idealWidth: Layout.terminalIdealWidth, maxWidth: .infinity)
        }
        .navigationTitle(lesson.title)
        .navigationSubtitle(subtitle)
        .toolbar {
            ToolbarItemGroup(placement: .navigation) {
                Button("Previous Lesson", systemImage: "chevron.backward") { model.goToPreviousLesson() }
                    .disabled(model.course?.lesson(before: lesson.id) == nil)
                    .help("Previous lesson (⌘[)")
                Button("Next Lesson", systemImage: "chevron.forward") { model.goToNextLesson() }
                    .disabled(model.course?.lesson(after: lesson.id) == nil)
                    .help("Next lesson (⌘])")
            }
            ToolbarItem(placement: .primaryAction) {
                Button("Reset Lesson…", systemImage: "arrow.counterclockwise") { model.confirmResetLesson = true }
                    .help("Return the Linux environment to this lesson's starting state (⇧⌘R)")
                    .disabled(model.containerState != .ready)
            }
        }
    }

    var subtitle: String {
        let module = model.course?.module(id: lesson.moduleID)
        let lessons = module.map { model.course?.lessons(in: $0) ?? [] } ?? []
        let index = (lessons.firstIndex { $0.id == lesson.id } ?? 0) + 1
        return "\(module?.title ?? "") · Lesson \(index) of \(lessons.count)"
    }
}
