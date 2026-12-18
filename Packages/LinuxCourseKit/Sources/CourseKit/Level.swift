import Foundation

/// The four course levels, in teaching order.
public enum Level: String, Sendable, Codable, CaseIterable, Comparable, Identifiable {
    case beginner
    case intermediate
    case advanced
    case expert

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .beginner: "Beginner"
        case .intermediate: "Intermediate"
        case .advanced: "Advanced"
        case .expert: "Expert"
        }
    }

    public static func < (lhs: Level, rhs: Level) -> Bool {
        allCases.firstIndex(of: lhs)! < allCases.firstIndex(of: rhs)!
    }
}
