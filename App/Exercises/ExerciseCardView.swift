import ContainerKit
import CourseKit
import DesignSystem
import SwiftUI

/// An exercise in the reading flow (docs/DESIGN.md §3.2). Passing is decided only by the
/// check script; a failure is shown calmly, never in red.
struct ExerciseCardView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let exercise: Exercise
    let lesson: Lesson
    let number: Int
    @FocusState private var isFocused: Bool

    var body: some View {
        let state = model.state(of: exercise, in: lesson)
        let passed = { if case .passed = state { true } else { false } }()
        let tone = lesson.level.tone

        VStack(alignment: .leading, spacing: Spacing.s) {
            header(passed: passed, tone: tone)
            ProseText(exercise.prompt)
            // While a failure is shown its callout carries the hint button; after a pass none is needed.
            HintsView(exercise: exercise, lesson: lesson, offersNextHint: !passed && !Self.isFailure(state))
            feedback(for: state)
            HStack {
                Spacer()
                checkButton(state: state, passed: passed, tone: tone)
            }
        }
        .padding(Spacing.m)
        .background(Surface.raised, in: .rect(cornerRadius: Radius.l))
        .overlay {
            RoundedRectangle(cornerRadius: Radius.l)
                .stroke(passed ? AnyShapeStyle(tone.accent) : AnyShapeStyle(Stroke.hairline),
                        lineWidth: passed ? StrokeWidth.emphasis : StrokeWidth.hairline)
        }
        .motion(.standard, value: passed)
        .focusable()
        .focused($isFocused)
        .onChange(of: isFocused) { _, focused in if focused { model.focusedExerciseID = exercise.id } }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Exercise \(number) of \(lesson.exercises.count), \(exercise.title), \(passed ? "passed" : "not passed")")
        .padding(.vertical, Spacing.xs)
    }

    static func isFailure(_ state: ExerciseRunState) -> Bool {
        if case .failed = state { return true }
        return false
    }

    private func header(passed: Bool, tone: LevelTone) -> some View {
        HStack(spacing: Spacing.xs) {
            Image(systemName: passed ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(passed ? AnyShapeStyle(tone.accent) : AnyShapeStyle(.secondary))
                // Under Reduce Motion the trigger never changes, so there's no bounce; the symbol cross-fades.
                .symbolEffect(.bounce, value: reduceMotion ? 0 : model.passCount(of: exercise, in: lesson))
                .contentTransition(.symbolEffect(.replace))
                .font(.title3)
                .accessibilityHidden(true)
            Text("Exercise \(number) · \(exercise.title)")
                .font(TypeScale.h4)
            Spacer()
            if passed {
                Text("Passed")
                    .font(TypeScale.meta.bold())
                    .foregroundStyle(tone.accent)
                    .transition(Motion.transition(reduceMotion: reduceMotion, edge: .trailing))
            }
        }
    }

    @ViewBuilder
    private func feedback(for state: ExerciseRunState) -> some View {
        switch state {
        case .passed(let message):
            Label(message, systemImage: "sparkles")
                .font(TypeScale.ui)
                .transition(Motion.transition(reduceMotion: reduceMotion))
        case .failed(let message):
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Label("Not quite yet", systemImage: "text.bubble")
                    .font(TypeScale.ui.bold())
                    .foregroundStyle(.secondary)
                Text(message)
                    .font(TypeScale.ui)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                if model.hintsRevealed(for: exercise, in: lesson) < exercise.hints.count {
                    Button("Show a Hint") { model.revealNextHint(for: exercise, in: lesson) }
                        .buttonStyle(.link)
                }
            }
            .padding(Spacing.s)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Surface.callout, in: .rect(cornerRadius: Radius.m))
            .transition(Motion.transition(reduceMotion: reduceMotion))
        case .errored(let message):
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Label("Couldn't run the check", systemImage: "exclamationmark.triangle")
                    .font(TypeScale.ui.bold())
                Text(message).font(TypeScale.ui)
                HStack {
                    if model.containerState != .ready {
                        Button("Start Environment") { Task { await model.startEnvironment() } }
                    }
                    Button("Try Again") { model.check(exercise, in: lesson) }
                }
            }
            .padding(Spacing.s)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Surface.callout, in: .rect(cornerRadius: Radius.m))
        case .preparing:
            Label("Preparing this exercise…", systemImage: "hourglass")
                .font(TypeScale.meta)
                .foregroundStyle(.secondary)
        case .idle, .checking:
            EmptyView()
        }
    }

    private func checkButton(state: ExerciseRunState, passed: Bool, tone: LevelTone) -> some View {
        Button {
            model.focusedExerciseID = exercise.id
            model.check(exercise, in: lesson)
        } label: {
            if state == .checking {
                HStack(spacing: Spacing.xs) {
                    ProgressView().controlSize(.small)
                    Text("Checking…")
                }
            } else {
                Text(passed ? "Check Again" : "Check")
            }
        }
        .buttonStyle(.borderedProminent)
        .tint(tone.fill)
        .disabled(state == .checking || state == .preparing || model.containerState != .ready)
        .help("Check this exercise (⌘↩)")
        .accessibilityHint("Runs the checker in your Linux environment")
    }
}

/// Hints revealed one at a time, in order; revealed hints persist.
private struct HintsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let exercise: Exercise
    let lesson: Lesson
    let offersNextHint: Bool

    var body: some View {
        let revealed = model.hintsRevealed(for: exercise, in: lesson)
        VStack(alignment: .leading, spacing: Spacing.xs) {
            ForEach(Array(exercise.hints.prefix(revealed).enumerated()), id: \.offset) { index, hint in
                Label {
                    Text(InlineMarkdown.attributed(hint)).font(TypeScale.ui)
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "lightbulb").foregroundStyle(.secondary)
                }
                .accessibilityLabel("Hint \(index + 1): \(hint)")
                .transition(Motion.transition(reduceMotion: reduceMotion))
            }
            if offersNextHint && revealed < exercise.hints.count {
                Button(revealed == 0 ? "Show Hint" : "Show Next Hint (\(revealed + 1) of \(exercise.hints.count))") {
                    model.revealNextHint(for: exercise, in: lesson)
                }
                .buttonStyle(.link)
                .help("Show the next hint (⇧⌘H)")
            }
        }
        .motion(.standard, value: revealed)
    }
}
