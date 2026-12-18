import CourseKit
import DesignSystem
import SwiftUI

/// The three-step first-run flow (docs/DESIGN.md §6.3).
struct OnboardingView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let step: OnboardingStep

    var body: some View {
        VStack(spacing: Spacing.xl) {
            PageIndicator(current: step)
            Group {
                switch step {
                case .welcome: WelcomeStep()
                case .docker: DockerCheckStep(title: "Check Docker", onBack: { model.advanceOnboarding(to: .welcome) },
                                              onContinue: { model.advanceOnboarding(to: .build) })
                case .build: BuildStep(onBack: { model.advanceOnboarding(to: .docker) })
                }
            }
            .transition(Motion.transition(reduceMotion: reduceMotion, edge: .trailing))
            .id(step)
        }
        .frame(maxWidth: Layout.onboardingWidth)
        .padding(Spacing.xxl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .motion(.standard, value: step)
    }
}

private struct PageIndicator: View {
    let current: OnboardingStep

    var body: some View {
        HStack(spacing: Spacing.xs) {
            ForEach(OnboardingStep.allCases, id: \.self) { step in
                Circle()
                    .fill(step <= current ? AnyShapeStyle(.tint) : AnyShapeStyle(.quaternary))
                    .frame(width: Spacing.xs, height: Spacing.xs)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Step \(current.rawValue + 1) of \(OnboardingStep.allCases.count)")
    }
}

private struct WelcomeStep: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(spacing: Spacing.l) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: Layout.onboardingIconSize, height: Layout.onboardingIconSize)
                .accessibilityHidden(true)
            Text("Learn Linux, hands-on")
                .font(.largeTitle.bold())
            Text("Read a short lesson, then try it for real in a Linux terminal right next to it. Every exercise is checked on the actual system.")
                .font(TypeScale.prose)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: Spacing.s) {
                ForEach(Level.allCases) { level in
                    LevelRow(level: level)
                }
            }
            .padding(Spacing.m)
            .background(Surface.raised, in: .rect(cornerRadius: Radius.l))
            .overlay(RoundedRectangle(cornerRadius: Radius.l).stroke(Stroke.hairline, lineWidth: StrokeWidth.hairline))

            Label("Everything runs in a private container. Nothing on your Mac is changed.", systemImage: "lock.shield")
                .font(TypeScale.meta)
                .foregroundStyle(.secondary)

            Button("Continue") { model.advanceOnboarding(to: .docker) }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .keyboardShortcut(.defaultAction)
        }
    }
}

private struct LevelRow: View {
    @Environment(AppModel.self) private var model
    let level: Level

    var summary: String {
        let modules = model.course?.levels.first { $0.level == level }?.modules.map(\.title) ?? []
        return modules.prefix(3).joined(separator: ", ") + (modules.count > 3 ? "…" : "")
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.s) {
            Image(systemName: "circle.fill")
                .foregroundStyle(level.tone.accent)
                .imageScale(.small)
                .accessibilityHidden(true)
            Text(level.title).bold()
                .frame(minWidth: Layout.onboardingLabelMinWidth, alignment: .leading)
            Text(summary).foregroundStyle(.secondary)
        }
        .font(TypeScale.ui)
        .accessibilityElement(children: .combine)
    }
}
