import CourseKit
import DesignSystem
import ProgressKit
import SwiftUI

/// The module's lessons with a completion indicator each (docs/DESIGN.md §6.1).
struct LessonListView: View {
    @Environment(AppModel.self) private var model
    let module: CourseModule

    var body: some View {
        @Bindable var model = model
        let lessons = model.course?.lessons(in: module) ?? []
        List(selection: $model.selectedLessonID) {
            Section {
                ForEach(lessons) { lesson in
                    LessonRow(lesson: lesson)
                        .tag(lesson.id)
                        .contextMenu {
                            Button("Open") { model.open(lessonID: lesson.id) }
                            Button("Reset Lesson…") {
                                model.open(lessonID: lesson.id)
                                Task { await model.resetLesson() }
                            }
                        }
                }
            } header: {
                ModuleHeader(module: module, lessons: lessons)
            }
        }
        .overlay {
            if lessons.isEmpty {
                ContentUnavailableView {
                    Label("Lessons on the way", systemImage: "hammer")
                } description: {
                    Text("“\(module.title)” is planned but not written yet. \(module.summary)")
                }
            }
        }
        .navigationTitle(module.title)
    }
}

private struct ModuleHeader: View {
    @Environment(AppModel.self) private var model
    let module: CourseModule
    let lessons: [Lesson]

    var body: some View {
        let completed = model.summary.completedCount(of: model.outlines(for: lessons))
        HStack(spacing: Spacing.xs) {
            ProgressRing(value: model.fraction(for: module), tint: module.level.tone.accent, size: .sidebar)
            Text("\(completed) of \(lessons.count) complete")
        }
        .accessibilityElement(children: .combine)
    }
}

struct LessonRow: View {
    @Environment(AppModel.self) private var model
    let lesson: Lesson

    var body: some View {
        let status = model.status(of: lesson)
        HStack(alignment: .firstTextBaseline, spacing: Spacing.s) {
            StatusSymbol(status: status, tint: lesson.level.tone.accent)
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(lesson.title).font(TypeScale.ui)
                Text("\(lesson.manifest.estimatedMinutes) min · \(lesson.exercises.count) exercise\(lesson.exercises.count == 1 ? "" : "s")")
                    .font(TypeScale.metaSmall)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, Spacing.xxs)
        .accessibilityElement(children: .combine)
        .accessibilityValue(status.accessibilityDescription)
    }
}

struct StatusSymbol: View {
    let status: LessonStatus
    let tint: Color

    var body: some View {
        switch status {
        case .notStarted:
            Image(systemName: "circle").foregroundStyle(.secondary)
        case .inProgress(let passed, let total):
            // The real share of exercises passed: a lesson that's only been opened shows an empty ring.
            // The hidden symbol keeps the row's size and baseline identical to the other states.
            Image(systemName: "circle")
                .hidden()
                .overlay {
                    ProgressRing(value: total > 0 ? Double(passed) / Double(total) : 0, tint: tint, size: .sidebar)
                }
        case .completed:
            Image(systemName: "checkmark.circle.fill").foregroundStyle(tint)
        }
    }
}

extension LessonStatus {
    var accessibilityDescription: String {
        switch self {
        case .notStarted: "Not started"
        case .inProgress(let passed, let total): "In progress, \(passed) of \(total) exercises passed"
        case .completed: "Completed"
        }
    }
}

