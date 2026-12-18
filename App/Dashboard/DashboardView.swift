import ContainerKit
import CourseKit
import DesignSystem
import SwiftUI

/// Overall progress, streak and "Continue where you left off" (docs/DESIGN.md §6.2).
struct DashboardView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.xxl) {
                Text(model.hasAnyProgress ? "Welcome back" : "Welcome")
                    .font(TypeScale.lessonTitle)
                    .accessibilityAddTraits(.isHeader)

                if model.hasAnyProgress {
                    overview
                } else {
                    ContentUnavailableView {
                        Label("Start your first lesson", systemImage: "terminal")
                    } description: {
                        Text("Begin with “Meet the shell”: ten minutes, two exercises.")
                    } actions: {
                        Button("Start “Meet the shell”") { model.open(lessonID: "shell-basics.meet-the-shell") }
                            .buttonStyle(.borderedProminent)
                            .tint(LevelTone.beginner.fill)
                    }
                }

                levels
                environment
            }
            .frame(maxWidth: Layout.readingMaxWidth, alignment: .leading)
            .padding(Spacing.xxl)
            .frame(maxWidth: .infinity)
        }
        .background(Surface.reading)
        .navigationTitle("Dashboard")
    }

    private var overview: some View {
        HStack(alignment: .center, spacing: Spacing.xxl) {
            ZStack {
                ProgressRing(value: model.overallFraction, tint: .accentColor, size: .overall)
                VStack(spacing: Spacing.xxs) {
                    Text(model.overallFraction, format: .percent.precision(.fractionLength(0)))
                        .font(.title.bold())
                        .monospacedDigit()
                    Text("overall").font(TypeScale.meta).foregroundStyle(.secondary)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Overall progress")
            .accessibilityValue(Text(model.overallFraction, format: .percent.precision(.fractionLength(0))))

            VStack(alignment: .leading, spacing: Spacing.m) {
                Label {
                    VStack(alignment: .leading, spacing: Spacing.xxs) {
                        Text(model.streak == 0 ? "No streak yet" : "\(model.streak)-day streak").font(TypeScale.h4)
                        Text(model.isTodayActive ? "You've practised today." : "Pass an exercise today to keep it going.")
                            .font(TypeScale.meta).foregroundStyle(.secondary)
                    }
                } icon: {
                    Image(systemName: "flame.fill").foregroundStyle(.orange)
                }
                .accessibilityElement(children: .combine)

                if let id = model.lessonToContinue, let lesson = model.course?.lesson(id: id) {
                    ContinueCard(lesson: lesson)
                }
            }
        }
    }

    private var levels: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            Text("Levels").font(TypeScale.h2).accessibilityAddTraits(.isHeader)
            Grid(horizontalSpacing: Spacing.xl, verticalSpacing: Spacing.l) {
                GridRow {
                    LevelTile(level: .beginner)
                    LevelTile(level: .intermediate)
                }
                GridRow {
                    LevelTile(level: .advanced)
                    LevelTile(level: .expert)
                }
            }
        }
    }

    private var environment: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Text("Environment").font(TypeScale.h2).accessibilityAddTraits(.isHeader)
            HStack(spacing: Spacing.s) {
                ContainerStatusBar().frame(maxWidth: Layout.statusSummaryMaxWidth, alignment: .leading)
                Spacer()
                Button(model.containerState == .ready ? "Stop" : "Start") { model.toggleEnvironment() }
                Button("Reset Everything…") { model.confirmResetEverything = true }
            }
        }
    }
}

private struct ContinueCard: View {
    @Environment(AppModel.self) private var model
    let lesson: Lesson

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text("Continue where you left off").font(TypeScale.meta).foregroundStyle(.secondary)
            Text(lesson.title).font(TypeScale.h3)
            Text(model.course?.module(id: lesson.moduleID)?.title ?? "")
                .font(TypeScale.meta).foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button("Continue") { model.open(lessonID: lesson.id) }
                    .buttonStyle(.borderedProminent)
                    .tint(lesson.level.tone.fill)
                    .help("Continue where you left off (⌘L)")
            }
        }
        .padding(Spacing.m)
        .background(Surface.raised, in: .rect(cornerRadius: Radius.l))
        .overlay(RoundedRectangle(cornerRadius: Radius.l).stroke(Stroke.hairline, lineWidth: StrokeWidth.hairline))
    }
}

private struct LevelTile: View {
    @Environment(AppModel.self) private var model
    let level: Level

    var body: some View {
        let fraction = model.fraction(for: level)
        HStack(spacing: Spacing.m) {
            ProgressRing(value: fraction, tint: level.tone.accent, size: .level)
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(level.title).font(TypeScale.h4)
                Text(fraction, format: .percent.precision(.fractionLength(0)))
                    .font(TypeScale.meta).foregroundStyle(.secondary).monospacedDigit()
            }
            Spacer()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(level.title)
        .accessibilityValue(Text(fraction, format: .percent.precision(.fractionLength(0))))
    }
}

/// Content column while the dashboard is selected: the next unfinished lessons.
struct UpNextList: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        let lessons = model.upNext
        List(selection: $model.selectedLessonID) {
            ForEach(lessons) { lesson in
                LessonRow(lesson: lesson).tag(lesson.id)
            }
        }
        .overlay {
            if lessons.isEmpty {
                ContentUnavailableView("All caught up", systemImage: "checkmark.seal",
                                       description: Text("You've finished every lesson written so far."))
            }
        }
        .navigationTitle("Up Next")
    }
}
