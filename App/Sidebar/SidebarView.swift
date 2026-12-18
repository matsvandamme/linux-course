import CourseKit
import DesignSystem
import ProgressKit
import SwiftUI

/// Levels with progress rings, and the modules under each (docs/DESIGN.md §6.1).
struct SidebarView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        List(selection: $model.sidebarSelection) {
            Label("Dashboard", systemImage: "house")
                .tag(SidebarItem.dashboard)

            ForEach(model.course?.levels ?? []) { level in
                Section {
                    ForEach(level.modules) { module in
                        ModuleRow(module: module)
                            .tag(SidebarItem.module(module.id))
                    }
                } header: {
                    LevelHeader(level: level)
                }
            }
        }
        .listStyle(.sidebar)
        .onChange(of: model.sidebarSelection) { _, selection in
            // Switching module clears a lesson from another module.
            if case .module(let id) = selection, model.selectedLesson?.moduleID != id { model.selectedLessonID = nil }
            if selection == .dashboard { model.selectedLessonID = nil }
        }
        .overlay {
            if model.course?.levels.isEmpty ?? true {
                ContentUnavailableView("Course content is missing", systemImage: "exclamationmark.triangle",
                                       description: Text("Reinstall the app."))
            }
        }
    }
}

private struct LevelHeader: View {
    @Environment(AppModel.self) private var model
    let level: CourseLevel

    var body: some View {
        let fraction = model.fraction(for: level.level)
        let lessons = model.course?.lessons(in: level.level) ?? []
        let completed = model.summary.completedCount(of: model.outlines(for: lessons))
        HStack(spacing: Spacing.xs) {
            ProgressRing(value: fraction, tint: level.level.tone.accent, size: .sidebar)
            Text(level.level.title)
            Spacer()
            if !lessons.isEmpty {
                Text("\(completed)/\(lessons.count)")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(level.level.title), \(Int((fraction * 100).rounded())) percent complete")
    }
}

private struct ModuleRow: View {
    @Environment(AppModel.self) private var model
    let module: CourseModule

    var body: some View {
        let lessons = model.course?.lessons(in: module) ?? []
        let completed = model.summary.completedCount(of: model.outlines(for: lessons))
        let isComplete = !lessons.isEmpty && completed == lessons.count
        HStack(spacing: Spacing.xs) {
            Label {
                Text(module.title)
                    .foregroundStyle(lessons.isEmpty ? .secondary : .primary)
            } icon: {
                Image(systemName: module.symbol)
                    .foregroundStyle(module.level.tone.accent)
            }
            Spacer(minLength: Spacing.xs)
            if isComplete {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(module.level.tone.accent)
            } else if !lessons.isEmpty {
                ProgressRing(value: model.fraction(for: module), tint: module.level.tone.accent, size: .sidebar)
            }
        }
        .contextMenu {
            Button("Show Lessons") { model.sidebarSelection = .module(module.id) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(lessons.isEmpty ? "Coming soon"
                            : isComplete ? "Completed"
                            : "\(completed) of \(lessons.count) lessons complete")
    }
}
