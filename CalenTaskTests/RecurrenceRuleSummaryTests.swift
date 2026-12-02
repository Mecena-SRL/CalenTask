import Foundation
import Testing
@testable import CalenTask

/// #20 — descrizione leggibile delle regole.
struct RecurrenceRuleSummaryTests {

    private var cal: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        c.firstWeekday = 2
        return c
    }

    @Test func simpleFrequencies() {
        #expect(RecurrenceRule(frequency: .daily).summary(calendar: cal) == "Ogni giorno")
        var r = RecurrenceRule(frequency: .daily)
        r.interval = 3
        #expect(r.summary(calendar: cal) == "Ogni 3 giorni")
        #expect(RecurrenceRule(frequency: .yearly).summary(calendar: cal) == "Ogni anno")
    }

    @Test func weeklyWeekdaysAreSortedFromMonday() {
        var r = RecurrenceRule(frequency: .weekly)
        r.interval = 2
        r.weekdays = [1, 6, 2]  // dom, ven, lun
        #expect(r.summary(calendar: cal) == "Ogni 2 settimane (lun, ven, dom)")
    }

    @Test func monthlyPositionAndLastDay() {
        var r = RecurrenceRule(frequency: .monthly)
        r.weekdays = [3]
        r.setPosition = 2
        #expect(r.summary(calendar: cal) == "Ogni mese, il 2° martedì")
        r.setPosition = -1
        #expect(r.summary(calendar: cal) == "Ogni mese, l'ultimo martedì")
        var last = RecurrenceRule(frequency: .monthly)
        last.lastDayOfMonth = true
        #expect(last.summary(calendar: cal) == "Ogni mese, ultimo giorno")
    }

    @Test func countAndExceptions() {
        var r = RecurrenceRule(frequency: .daily)
        r.count = 5
        r.exceptions = [Date(timeIntervalSince1970: 0)]
        #expect(r.summary(calendar: cal) == "Ogni giorno · 5 volte · 1 eccezione")
    }
}
