import Foundation
import Testing
@testable import CalenTask

/// #20 — espansione virtuale delle regole di ricorrenza.
struct RecurrenceRuleTests {

    private var cal: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        c.firstWeekday = 2
        return c
    }

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 9) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
    }

    private func days(_ dates: [Date]) -> [Int] {
        dates.map { cal.component(.day, from: $0) }
    }

    @Test func weeklyMondayWednesdayFriday() {
        var rule = RecurrenceRule(frequency: .weekly)
        rule.weekdays = [2, 4, 6]
        // 2026-12-07 è lunedì
        let out = rule.occurrences(
            startingAt: date(2026, 12, 7), from: date(2026, 12, 7),
            through: date(2026, 12, 13, 23), calendar: cal)
        #expect(days(out) == [7, 9, 11])
    }

    @Test func secondTuesdayOfMonth() {
        var rule = RecurrenceRule(frequency: .monthly)
        rule.weekdays = [3]
        rule.setPosition = 2
        let out = rule.occurrences(
            startingAt: date(2026, 12, 1), from: date(2026, 12, 1),
            through: date(2027, 2, 28), calendar: cal)
        #expect(days(out) == [8, 12, 9])
    }

    @Test func lastDayOfMonth() {
        var rule = RecurrenceRule(frequency: .monthly)
        rule.lastDayOfMonth = true
        let out = rule.occurrences(
            startingAt: date(2027, 1, 31), from: date(2027, 1, 1),
            through: date(2027, 3, 31, 23), calendar: cal)
        #expect(days(out) == [31, 28, 31])
    }

    @Test func countAndExceptions() {
        var rule = RecurrenceRule(frequency: .daily)
        rule.count = 4
        rule.exceptions = [date(2026, 12, 2, 0)]
        let out = rule.occurrences(
            startingAt: date(2026, 12, 1), from: date(2026, 12, 1),
            through: date(2026, 12, 31), calendar: cal)
        #expect(days(out) == [1, 3, 4])  // il 2 è escluso ma conta
    }

    @Test func untilIsInclusiveAndIntervalApplies() {
        var rule = RecurrenceRule(frequency: .daily)
        rule.interval = 3
        rule.until = date(2026, 12, 10)
        let out = rule.occurrences(
            startingAt: date(2026, 12, 1), from: date(2026, 12, 1),
            through: date(2027, 1, 1), calendar: cal)
        #expect(days(out) == [1, 4, 7, 10])
    }

    @Test func monthlyThe31stSkipsShortMonths() {
        let rule = RecurrenceRule(frequency: .monthly)
        let out = rule.occurrences(
            startingAt: date(2027, 1, 31), from: date(2027, 1, 1),
            through: date(2027, 4, 30), calendar: cal)
        #expect(days(out) == [31, 31])  // gennaio e marzo
    }

    @Test func nextFiveFromLaterDate() {
        var rule = RecurrenceRule(frequency: .weekly)
        rule.weekdays = [2]
        let out = rule.next(
            5, startingAt: date(2026, 12, 7), after: date(2026, 12, 20), calendar: cal)
        #expect(days(out) == [21, 28, 4, 11, 18])
    }
}
