import Foundation
import Testing
@testable import CalenTask

struct RecurrenceExpansionTests {
    private let cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(secondsFromGMT: 0)!
        c.firstWeekday = 2
        return c
    }()

    private func date(_ day: Int, _ hour: Int = 9) -> Date {
        cal.date(from: DateComponents(year: 2026, month: 3, day: day, hour: hour))!
    }

    @Test func escludeLaPrimaOccorrenzaReale() {
        let rule = RecurrenceRule(frequency: .daily)
        let dates = RecurrenceExpansion.virtualDates(
            rule: rule, start: date(2), from: date(1, 0), through: date(5, 23), calendar: cal
        )
        #expect(dates == [date(3), date(4), date(5)])
    }

    @Test func rispettaIlLimite() {
        let rule = RecurrenceRule(frequency: .daily)
        let dates = RecurrenceExpansion.virtualDates(
            rule: rule, start: date(2), from: date(1, 0), through: date(30), limit: 2, calendar: cal
        )
        #expect(dates == [date(3), date(4)])
    }

    @Test func soloQuestaAggiungeEccezioneUnaVolta() {
        let rule = RecurrenceRule(frequency: .daily)
        let once = rule.skipping(date(4), calendar: cal)
        #expect(once.skipping(date(4, 18), calendar: cal).exceptions.count == 1)
        let dates = RecurrenceExpansion.virtualDates(
            rule: once, start: date(2), from: date(1, 0), through: date(5, 23), calendar: cal
        )
        #expect(dates == [date(3), date(5)])
    }

    @Test func questaEFutureTerminaIlGiornoPrima() {
        var rule = RecurrenceRule(frequency: .daily)
        rule.count = 10
        let ended = rule.endingBefore(date(4), calendar: cal)
        #expect(ended.count == nil)
        let dates = ended.occurrences(
            startingAt: date(2), from: date(1, 0), through: date(9), calendar: cal
        )
        #expect(dates == [date(2), date(3)])
    }
}
