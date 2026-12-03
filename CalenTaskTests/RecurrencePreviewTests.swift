import Foundation
import Testing
@testable import CalenTask

struct RecurrencePreviewTests {
    @Test func anteprimaRestituisceCinqueDateOrdinate() {
        let cal = Calendar.app
        let start = cal.date(from: DateComponents(year: 2026, month: 1, day: 5, hour: 9))!
        let rule = RecurrenceRule(frequency: .daily)
        let dates = RecurrencePreview.dates(rule: rule, start: start)
        #expect(dates.count == 5)
        #expect(dates == dates.sorted())
        #expect(dates.first == start)
    }

    @Test func anteprimaRispettaIlNumeroDiOccorrenze() {
        let cal = Calendar.app
        let start = cal.date(from: DateComponents(year: 2026, month: 1, day: 5, hour: 9))!
        var rule = RecurrenceRule(frequency: .daily)
        rule.count = 3
        #expect(RecurrencePreview.dates(rule: rule, start: start).count == 3)
    }
}
