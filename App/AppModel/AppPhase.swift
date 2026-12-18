import ContainerKit

/// Where the window is: first-run onboarding, the setup screen for later launches, or the course.
enum AppPhase: Equatable {
    case loading
    case onboarding(OnboardingStep)
    /// Later launches when Docker or the image isn't ready.
    case setup
    case main
}

enum OnboardingStep: Int, CaseIterable, Comparable {
    case welcome, docker, build

    static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
}

enum BuildState: Equatable {
    case idle
    case building(BuildProgress)
    case failed(step: String, details: String)
    case finished
}

enum SidebarItem: Hashable {
    case dashboard
    case module(String)
}

/// The visible state of one exercise card.
enum ExerciseRunState: Equatable {
    case idle
    case preparing
    case checking
    case passed(String)
    case failed(String)
    case errored(String)
}
