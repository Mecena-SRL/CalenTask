import Foundation

/// #20 — Espansione virtuale di una serie: le occorrenze future non sono
/// record, vengono calcolate dalla regola dentro l'intervallo visibile.
enum RecurrenceExpansion {
    /// Date delle occorrenze virtuali di `rule` tra `from` e `through`.
    /// Esclude l'occorrenza di `start`: è già il record reale della serie.
    static func virtualDates(
        rule: RecurrenceRule, start: Date, from: Date, through: Date,
        limit: Int = 500, calendar: Calendar
    ) -> [Date] {
        rule.occurrences(
            startingAt: start, from: from, through: through,
            limit: limit + 1, calendar: calendar
        )
        .filter { $0 != start }
        .prefix(limit)
        .map { $0 }
    }
}

extension RecurrenceRule {
    /// "Solo questa": aggiunge `date` alle eccezioni (EXDATE), senza duplicati.
    func skipping(_ date: Date, calendar: Calendar) -> RecurrenceRule {
        guard !exceptions.contains(where: { calendar.isDate($0, inSameDayAs: date) })
        else { return self }
        var copy = self
        copy.exceptions.append(date)
        return copy
    }

    /// "Questa e future": la serie termina il giorno prima di `date`
    /// (azzerando `count`, che non avrebbe più senso).
    func endingBefore(_ date: Date, calendar: Calendar) -> RecurrenceRule {
        var copy = self
        copy.count = nil
        let day = calendar.startOfDay(for: date)
        copy.until = calendar.date(byAdding: .second, value: -1, to: day)
        return copy
    }
}
