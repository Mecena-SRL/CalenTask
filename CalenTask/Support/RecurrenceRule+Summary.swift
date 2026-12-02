import Foundation

/// Descrizione leggibile di una `RecurrenceRule` (#20), per l'editor e
/// l'anteprima "prossime date". Funzione pura: nessuna dipendenza dallo schema.
extension RecurrenceRule {

    /// Es. "Ogni 2 settimane (lun, mer)", "Ogni mese, il 2° martedì · fino al 31/12/2026".
    func summary(calendar: Calendar = .app) -> String {
        var text = baseSummary(calendar: calendar)
        if let count {
            text += " · \(count) volte"
        } else if let until {
            let f = DateFormatter()
            f.calendar = calendar
            f.locale = Locale(identifier: "it_IT")
            f.dateStyle = .short
            f.timeStyle = .none
            text += " · fino al \(f.string(from: until))"
        }
        if !exceptions.isEmpty {
            text += " · \(exceptions.count) \(exceptions.count == 1 ? "eccezione" : "eccezioni")"
        }
        return text
    }

    private func baseSummary(calendar: Calendar) -> String {
        let n = max(1, interval)
        switch frequency {
        case .daily:
            return n == 1 ? "Ogni giorno" : "Ogni \(n) giorni"
        case .weekly:
            let base = n == 1 ? "Ogni settimana" : "Ogni \(n) settimane"
            guard !weekdays.isEmpty else { return base }
            return "\(base) (\(weekdayNames(short: true).joined(separator: ", ")))"
        case .monthly:
            let base = n == 1 ? "Ogni mese" : "Ogni \(n) mesi"
            if lastDayOfMonth { return "\(base), ultimo giorno" }
            guard let day = weekdays.first, weekdays.count == 1, let pos = setPosition else {
                return base
            }
            let name = Self.weekdayName(day, short: false)
            return pos == -1 ? "\(base), l'ultimo \(name)" : "\(base), il \(pos)° \(name)"
        case .yearly:
            return n == 1 ? "Ogni anno" : "Ogni \(n) anni"
        }
    }

    /// Dal lunedì alla domenica, come nelle viste calendario.
    private func weekdayNames(short: Bool) -> [String] {
        weekdays
            .sorted { ($0 + 5) % 7 < ($1 + 5) % 7 }
            .map { Self.weekdayName($0, short: short) }
    }

    private static func weekdayName(_ weekday: Int, short: Bool) -> String {
        let long = ["domenica", "lunedì", "martedì", "mercoledì", "giovedì", "venerdì", "sabato"]
        let name = long[(weekday - 1 + 7) % 7]
        return short ? String(name.prefix(3)) : name
    }
}
