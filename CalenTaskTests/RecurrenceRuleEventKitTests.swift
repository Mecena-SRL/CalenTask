import EventKit
import Foundation
import Testing
@testable import CalenTask

/// #20 — import/export fedele verso `EKRecurrenceRule`.
struct RecurrenceRuleEventKitTests {

    @Test func weeklyRoundTrip() throws {
        var rule = RecurrenceRule(frequency: .weekly)
        rule.interval = 2
        rule.weekdays = [2, 4, 6]
        rule.count = 10
        let back = try #require(RecurrenceRule(eventKit: rule.eventKitRule))
        #expect(back == rule)
    }

    @Test func monthlySecondTuesdayRoundTrip() throws {
        var rule = RecurrenceRule(frequency: .monthly)
        rule.weekdays = [3]
        rule.setPosition = 2
        let back = try #require(RecurrenceRule(eventKit: rule.eventKitRule))
        #expect(back == rule)
    }

    @Test func lastDayOfMonthRoundTrip() throws {
        var rule = RecurrenceRule(frequency: .monthly)
        rule.lastDayOfMonth = true
        let back = try #require(RecurrenceRule(eventKit: rule.eventKitRule))
        #expect(back.lastDayOfMonth)
    }

    @Test func untilRoundTrip() throws {
        var rule = RecurrenceRule(frequency: .daily)
        rule.until = Date(timeIntervalSince1970: 1_800_000_000)
        let back = try #require(RecurrenceRule(eventKit: rule.eventKitRule))
        #expect(back.until == rule.until)
    }

    @Test func unsupportedPartsAreRejected() {
        let ek = EKRecurrenceRule(
            recurrenceWith: .yearly, interval: 1, daysOfTheWeek: nil,
            daysOfTheMonth: nil, monthsOfTheYear: [1, 6], weeksOfTheYear: nil,
            daysOfTheYear: nil, setPositions: nil, end: nil)
        #expect(RecurrenceRule(eventKit: ek) == nil)
    }
}
