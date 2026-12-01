import EventKit
import Foundation

/// Mappatura 1:1 tra `RecurrenceRule` ed `EKRecurrenceRule` (#20).
/// EventKit non ha EXDATE: `exceptions` resta solo nell'app.
extension RecurrenceRule {

    /// `nil` se la regola EventKit usa parti che il nostro modello non sa
    /// rappresentare (giorni dell'anno, mesi, posizioni multiple…): meglio
    /// non importarla che importarla sbagliata.
    init?(eventKit rule: EKRecurrenceRule) {
        guard let frequency = RecurrenceFrequency(ekFrequency: rule.frequency),
              rule.daysOfTheYear == nil, rule.weeksOfTheYear == nil,
              rule.monthsOfTheYear == nil, rule.setPositions == nil
        else { return nil }

        var mapped = RecurrenceRule(frequency: frequency)
        mapped.interval = max(1, rule.interval)

        let days = rule.daysOfTheWeek ?? []
        mapped.weekdays = days.map(\.dayOfTheWeek.rawValue)
        if frequency == .monthly {
            let positions = Set(days.map(\.weekNumber))
            if positions.count == 1, let p = positions.first, p != 0 { mapped.setPosition = p }
            else if positions.count > 1 { return nil }
        }

        if let monthDays = rule.daysOfTheMonth?.map(\.intValue) {
            guard monthDays == [-1] else { return nil }
            mapped.lastDayOfMonth = true
        }

        if let end = rule.recurrenceEnd {
            if let until = end.endDate { mapped.until = until }
            else if end.occurrenceCount > 0 { mapped.count = end.occurrenceCount }
        }
        self = mapped
    }

    var eventKitRule: EKRecurrenceRule {
        let days: [EKRecurrenceDayOfWeek]? = weekdays.isEmpty ? nil : weekdays.compactMap {
            guard let day = EKWeekday(rawValue: $0) else { return nil }
            if frequency == .monthly, let setPosition {
                return EKRecurrenceDayOfWeek(day, weekNumber: setPosition)
            }
            return EKRecurrenceDayOfWeek(day)
        }
        let end: EKRecurrenceEnd?
        if let count { end = EKRecurrenceEnd(occurrenceCount: count) }
        else if let until { end = EKRecurrenceEnd(end: until) }
        else { end = nil }

        return EKRecurrenceRule(
            recurrenceWith: frequency.ekFrequency,
            interval: max(1, interval),
            daysOfTheWeek: days,
            daysOfTheMonth: lastDayOfMonth ? [NSNumber(value: -1)] : nil,
            monthsOfTheYear: nil, weeksOfTheYear: nil, daysOfTheYear: nil,
            setPositions: nil, end: end
        )
    }
}
