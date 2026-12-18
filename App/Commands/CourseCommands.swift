import ContainerKit
import CourseKit
import SwiftUI

/// Menu bar commands: every action is reachable from the keyboard (docs/DESIGN.md §4).
struct CourseCommands: Commands {
    let model: AppModel

    var body: some Commands {
        CommandGroup(replacing: .newItem) {}

        CommandMenu("Course") {
            Button("Show Dashboard") { model.showDashboard() }
                .keyboardShortcut("d", modifiers: [.command, .shift])
            Button("Continue Where You Left Off") { model.continueWhereLeftOff() }
                .keyboardShortcut("l", modifiers: .command)
                .disabled(model.lessonToContinue == nil || model.phase != .main)
            Divider()
            Button("Next Lesson") { model.goToNextLesson() }
                .keyboardShortcut("]", modifiers: .command)
                .disabled(model.selectedLessonID.flatMap { model.course?.lesson(after: $0) } == nil)
            Button("Previous Lesson") { model.goToPreviousLesson() }
                .keyboardShortcut("[", modifiers: .command)
                .disabled(model.selectedLessonID.flatMap { model.course?.lesson(before: $0) } == nil)
            Divider()
            Button(model.containerState == .ready ? "Stop Environment" : "Start Environment") { model.toggleEnvironment() }
                .keyboardShortcut("e", modifiers: [.command, .shift])
                .disabled(model.phase != .main)
            Button("Rebuild Course Image…") { model.buildImage() }
                .disabled(!model.engineIsReady)
            Divider()
            Button("Reset Lesson…") { model.confirmResetLesson = true }
                .keyboardShortcut("r", modifiers: [.command, .shift])
                .disabled(model.selectedLesson == nil || model.containerState != .ready)
            Button("Reset Everything…") { model.confirmResetEverything = true }
                .keyboardShortcut("r", modifiers: [.command, .shift, .option])
                .disabled(model.phase != .main)
        }

        CommandMenu("Exercise") {
            Button("Check Exercise") { model.checkCurrentExercise() }
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(!model.canCheck)
            Button("Show Next Hint") { model.revealNextHintForCurrentExercise() }
                .keyboardShortcut("h", modifiers: [.command, .shift])
                .disabled(model.currentExercise == nil)
            Divider()
            Button("Focus Terminal or Lesson") { model.toggleTerminalFocus() }
                .keyboardShortcut("`", modifiers: .control)
        }
    }
}
