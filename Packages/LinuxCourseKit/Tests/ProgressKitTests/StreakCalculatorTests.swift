import Foundation
import Testing
@testable import ProgressKit

struct StreakCalculatorTests {
    static func calendar(_ identifier: String) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: identifier)!
        return calendar
    }

    static func date(_ text: String, _ zone: String = "Europe/Brussels") -> Date {
        let formatter = ISO8601DateFormatter()
        formatter.timeZone = TimeZone(identifier: zone)
        formatter.formatOptions = [.withFullDate, .withTime, .withColonSeparatorInTime, .withDashSeparatorInDate]
        return formatter.date(from: text)!
    }

    let brussels = StreakCalculator(calendar: calendar("Europe/Brussels"))

    @Test func noActivityMeansNoStreak() {
        #expect(brussels.currentStreak(activity: [], now: Self.date("2026-12-18T10:00:00")) == 0)
    }

    @Test func consecutiveDaysEndingToday() {
        let activity = ["2026-12-16T09:00:00", "2026-12-17T23:59:00", "2026-12-18T00:01:00", "2026-12-18T08:00:00"].map { Self.date($0) }
        #expect(brussels.currentStreak(activity: activity, now: Self.date("2026-12-18T10:00:00")) == 3)
        #expect(brussels.isTodayActive(activity: activity, now: Self.date("2026-12-18T10:00:00")))
    }

    @Test func streakSurvivesUntilTheEndOfToday() {
        let activity = ["2026-12-16T09:00:00", "2026-12-17T09:00:00"].map { Self.date($0) }
        #expect(brussels.currentStreak(activity: activity, now: Self.date("2026-12-18T22:00:00")) == 2)
        #expect(!brussels.isTodayActive(activity: activity, now: Self.date("2026-12-18T22:00:00")))
    }

    @Test func aMissedDayBreaksTheStreak() {
        let activity = ["2026-12-14T09:00:00", "2026-12-15T09:00:00", "2026-12-17T09:00:00", "2026-12-18T09:00:00"].map { Self.date($0) }
        #expect(brussels.currentStreak(activity: activity, now: Self.date("2026-12-18T10:00:00")) == 2)
        #expect(brussels.currentStreak(activity: Array(activity.prefix(2)), now: Self.date("2026-12-18T10:00:00")) == 0)
    }

    @Test func daylightSavingChangeDoesNotBreakTheStreak() {
        // Europe/Brussels switches to CEST on 2026-03-29 (a 23-hour day).
        let activity = ["2026-03-28T23:30:00", "2026-03-29T00:30:00", "2026-03-30T23:30:00"].map { Self.date($0) }
        #expect(brussels.currentStreak(activity: activity, now: Self.date("2026-03-30T23:45:00")) == 3)
    }

    @Test func daysAreLocalCalendarDays() {
        // 23:30 UTC on the 17th is already the 18th in Brussels but still the 17th in New York.
        let utc = Self.date("2026-12-17T23:30:00", "UTC")
        let now = Self.date("2026-12-18T12:00:00", "UTC")
        #expect(brussels.isTodayActive(activity: [utc], now: now))
        let newYork = StreakCalculator(calendar: Self.calendar("America/New_York"))
        #expect(!newYork.isTodayActive(activity: [utc], now: now))
        #expect(newYork.currentStreak(activity: [utc], now: now) == 1)
    }
}

struct ProgressSummaryTests {
    let lessons = [
        ProgressSummary.LessonOutline(id: "shell-basics.meet-the-shell", exerciseIDs: ["a", "b"]),
        ProgressSummary.LessonOutline(id: "shell-basics.command-anatomy", exerciseIDs: ["c"]),
        ProgressSummary.LessonOutline(id: "shell-basics.getting-help", exerciseIDs: ["d", "e"]),
    ]
    let t0 = Date(timeIntervalSince1970: 1_000_000)

    @Test func statusesAndFractions() {
        let snapshot = ProgressSnapshot(
            lessons: [.init(lessonID: "shell-basics.meet-the-shell", lastOpenedAt: t0),
                      .init(lessonID: "shell-basics.command-anatomy", lastOpenedAt: t0)],
            exercises: [.init(lessonID: "shell-basics.meet-the-shell", exerciseID: "a", attempts: 2, passedAt: t0),
                        .init(lessonID: "shell-basics.meet-the-shell", exerciseID: "b", attempts: 1, passedAt: t0),
                        .init(lessonID: "shell-basics.getting-help", exerciseID: "d", attempts: 3, hintsRevealed: 2)]
        )
        let summary = ProgressSummary(snapshot: snapshot)
        #expect(summary.status(of: lessons[0]) == .completed)
        #expect(summary.status(of: lessons[1]) == .inProgress(passed: 0, total: 1))
        #expect(summary.status(of: lessons[2]) == .notStarted)
        #expect(summary.fraction(of: lessons) == 0.4)
        #expect(summary.completedCount(of: lessons) == 1)
        #expect(snapshot.hintsRevealed(lessonID: "shell-basics.getting-help", exerciseID: "d") == 2)
        #expect(ProgressSummary(snapshot: .empty).fraction(of: []) == 0)
    }

    @Test func continuePrefersTheMostRecentlyOpenedUnfinishedLesson() {
        let snapshot = ProgressSnapshot(
            lessons: [.init(lessonID: "shell-basics.meet-the-shell", lastOpenedAt: t0.addingTimeInterval(500)),
                      .init(lessonID: "shell-basics.getting-help", lastOpenedAt: t0.addingTimeInterval(100))],
            exercises: [.init(lessonID: "shell-basics.meet-the-shell", exerciseID: "a", passedAt: t0),
                        .init(lessonID: "shell-basics.meet-the-shell", exerciseID: "b", passedAt: t0)]
        )
        let summary = ProgressSummary(snapshot: snapshot)
        // meet-the-shell is complete, so the most recent *unfinished* one wins.
        #expect(summary.lessonToContinue(in: lessons) == "shell-basics.getting-help")
        #expect(summary.upNext(in: lessons, limit: 5) == ["shell-basics.command-anatomy", "shell-basics.getting-help"])
    }

    @Test func continueFallsBackToTheFirstUnfinishedLesson() {
        #expect(ProgressSummary(snapshot: .empty).lessonToContinue(in: lessons) == "shell-basics.meet-the-shell")
    }

    @Test func continueIsNilWhenEverythingIsDone() {
        let all = lessons.flatMap { lesson in lesson.exerciseIDs.map {
            ProgressSnapshot.ExerciseRecord(lessonID: lesson.id, exerciseID: $0, passedAt: t0)
        } }
        #expect(ProgressSummary(snapshot: ProgressSnapshot(exercises: all)).lessonToContinue(in: lessons) == nil)
    }
}
