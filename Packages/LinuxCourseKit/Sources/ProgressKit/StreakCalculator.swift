import Foundation

/// Computes the learning streak (ARCHITECTURE.md §12): consecutive local calendar days with at least
/// one passed exercise, ending today, or yesterday if nothing has been passed yet today.
public struct StreakCalculator: Sendable {
    public var calendar: Calendar

    public init(calendar: Calendar = .current) {
        self.calendar = calendar
    }

    public func currentStreak(activity: [Date], now: Date) -> Int {
        let days = Set(activity.map { calendar.startOfDay(for: $0) })
        let today = calendar.startOfDay(for: now)
        guard var cursor = days.contains(today) ? today : calendar.date(byAdding: .day, value: -1, to: today),
              days.contains(cursor) else { return 0 }
        var streak = 0
        while days.contains(cursor) {
            streak += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = previous
        }
        return streak
    }

    /// Whether today already counts towards the streak.
    public func isTodayActive(activity: [Date], now: Date) -> Bool {
        activity.contains { calendar.isDate($0, inSameDayAs: now) }
    }
}
