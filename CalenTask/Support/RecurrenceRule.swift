import Foundation

/// Regola di ricorrenza in stile RRULE (#20). Valore puro: non tocca lo schema
/// SwiftData e non crea record. Serve a espandere in modo virtuale le
/// occorrenze di una serie dentro un intervallo (calendario, anteprima).
struct RecurrenceRule: Codable, Equatable, Sendable {
    var frequency: RecurrenceFrequency
    var interval: Int = 1
    /// Giorni della settimana come `Calendar.component(.weekday)`: 1 = domenica … 7 = sabato.
    var weekdays: [Int] = []
    /// Con frequenza mensile e `weekdays`: 1…4 = "il 1°…4°", -1 = "l'ultimo".
    var setPosition: Int?
    /// Mensile: ultimo giorno del mese.
    var lastDayOfMonth = false
    /// Fine dopo N occorrenze (contate prima delle eccezioni, come in RFC 5545).
    var count: Int?
    /// Fine a una data (inclusa).
    var until: Date?
    /// Giorni esclusi (EXDATE): conta solo il giorno.
    var exceptions: [Date] = []

    /// Occorrenze con orario di `start`, comprese tra `from` e `through` (inclusi).
    /// La prima è sempre `start` quando la regola la genera. `limit` protegge
    /// da regole degeneri.
    func occurrences(
        startingAt start: Date, from: Date, through: Date,
        limit: Int = 500, calendar: Calendar
    ) -> [Date] {
        let step = max(1, interval)
        let end = min(through, until ?? .distantFuture)
        guard end >= from, end >= start else { return [] }

        var result: [Date] = []
        var generated = 0
        let time = calendar.dateComponents([.hour, .minute, .second], from: start)

        for k in 0..<20_000 {
            let (candidates, periodStart) = period(
                index: k * step, start: start, time: time, calendar: calendar
            )
            if let periodStart, periodStart > end { break }
            for date in candidates.sorted() where date >= start {
                if date > end { return result }
                generated += 1
                if let count, generated > count { return result }
                if date >= from, !isException(date, calendar: calendar) {
                    result.append(date)
                    if result.count >= limit { return result }
                }
            }
        }
        return result
    }

    /// Le prossime `n` occorrenze da `from` in poi (per l'anteprima "prossime 5 date").
    func next(
        _ n: Int, startingAt start: Date, after from: Date, calendar: Calendar
    ) -> [Date] {
        let horizon = calendar.date(byAdding: .year, value: 50, to: from) ?? .distantFuture
        return occurrences(
            startingAt: start, from: from, through: horizon, limit: n, calendar: calendar
        )
    }

    // MARK: Interni

    private func isException(_ date: Date, calendar: Calendar) -> Bool {
        exceptions.contains { calendar.isDate($0, inSameDayAs: date) }
    }

    /// Candidati del periodo `offset` (giorni/settimane/mesi/anni dopo `start`)
    /// e inizio del periodo, per sapere quando fermarsi.
    private func period(
        index offset: Int, start: Date, time: DateComponents, calendar: Calendar
    ) -> ([Date], Date?) {
        switch frequency {
        case .daily:
            let d = calendar.date(byAdding: .day, value: offset, to: start)
            return (d.map { [$0] } ?? [], d)
        case .weekly:
            guard let week = calendar.dateInterval(of: .weekOfYear, for: start),
                  let base = calendar.date(byAdding: .weekOfYear, value: offset, to: week.start)
            else { return ([], nil) }
            let days = weekdays.isEmpty ? [calendar.component(.weekday, from: start)] : weekdays
            let dates = days.compactMap { weekday -> Date? in
                let delta = (weekday - calendar.firstWeekday + 7) % 7
                guard let day = calendar.date(byAdding: .day, value: delta, to: base) else {
                    return nil
                }
                return calendar.date(
                    bySettingHour: time.hour ?? 0, minute: time.minute ?? 0,
                    second: time.second ?? 0, of: day
                )
            }
            return (dates, base)
        case .monthly:
            guard let monthStart = shiftedMonthStart(start, by: offset, calendar: calendar)
            else { return ([], nil) }
            return (monthlyDates(in: monthStart, start: start, time: time, calendar: calendar),
                    monthStart)
        case .yearly:
            guard let yearStart = calendar.date(byAdding: .year, value: offset, to: start)
            else { return ([], nil) }
            let s = calendar.dateComponents([.month, .day], from: start)
            let y = calendar.component(.year, from: yearStart)
            let d = make(y, s.month ?? 1, s.day ?? 1, time, calendar)
            return (d.map { [$0] } ?? [], yearStart)
        }
    }

    private func shiftedMonthStart(_ start: Date, by offset: Int, calendar: Calendar) -> Date? {
        var c = calendar.dateComponents([.year, .month], from: start)
        c.day = 1
        guard let first = calendar.date(from: c) else { return nil }
        return calendar.date(byAdding: .month, value: offset, to: first)
    }

    private func monthlyDates(
        in monthStart: Date, start: Date, time: DateComponents, calendar: Calendar
    ) -> [Date] {
        let c = calendar.dateComponents([.year, .month], from: monthStart)
        guard let y = c.year, let m = c.month,
              let days = calendar.range(of: .day, in: .month, for: monthStart)?.count
        else { return [] }

        if lastDayOfMonth {
            return make(y, m, days, time, calendar).map { [$0] } ?? []
        }
        if !weekdays.isEmpty {
            let matching = (1...days).compactMap { day -> Date? in
                guard let d = make(y, m, day, time, calendar),
                      weekdays.contains(calendar.component(.weekday, from: d)) else { return nil }
                return d
            }
            guard let pos = setPosition else { return matching }
            let i = pos > 0 ? pos - 1 : matching.count + pos
            return matching.indices.contains(i) ? [matching[i]] : []
        }
        let dayOfMonth = calendar.component(.day, from: start)
        guard dayOfMonth <= days else { return [] }  // il mese non ha quel giorno
        return make(y, m, dayOfMonth, time, calendar).map { [$0] } ?? []
    }

    private func make(
        _ y: Int, _ m: Int, _ d: Int, _ time: DateComponents, _ calendar: Calendar
    ) -> Date? {
        var c = DateComponents(year: y, month: m, day: d)
        c.hour = time.hour
        c.minute = time.minute
        c.second = time.second
        guard let date = calendar.date(from: c),
              calendar.component(.month, from: date) == m else { return nil }
        return date
    }
}
