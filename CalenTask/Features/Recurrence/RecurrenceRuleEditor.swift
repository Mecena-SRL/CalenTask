import SwiftUI

/// Editor di una `RecurrenceRule` (#20) con anteprima "prossime 5 date".
/// Lavora su un valore puro: chi lo usa decide quando e come salvarlo.
struct RecurrenceRuleEditor: View {
    @Binding var rule: RecurrenceRule
    /// Data di inizio della serie, da cui partono le occorrenze.
    let start: Date

    private enum End: String, CaseIterable, Identifiable {
        case never, count, until
        var id: String { rawValue }
        var label: String {
            switch self {
            case .never: "Mai"
            case .count: "Dopo N volte"
            case .until: "Alla data"
            }
        }
    }

    private var end: Binding<End> {
        Binding(
            get: { rule.count != nil ? .count : (rule.until != nil ? .until : .never) },
            set: { value in
                switch value {
                case .never: rule.count = nil; rule.until = nil
                case .count: rule.count = rule.count ?? 10; rule.until = nil
                case .until:
                    rule.count = nil
                    rule.until = rule.until ?? Calendar.app.date(byAdding: .month, value: 3, to: start)
                }
            }
        )
    }

    var body: some View {
        Form {
            Section("Ripetizione") {
                Picker("Frequenza", selection: $rule.frequency) {
                    ForEach(RecurrenceFrequency.allCases) { Text($0.label).tag($0) }
                }
                Stepper("Ogni \(rule.interval)", value: $rule.interval, in: 1...99)
                if rule.frequency == .weekly || rule.frequency == .monthly {
                    weekdayPicker
                }
                if rule.frequency == .monthly {
                    Toggle("Ultimo giorno del mese", isOn: $rule.lastDayOfMonth)
                }
            }
            Section("Fine") {
                Picker("Termina", selection: end) {
                    ForEach(End.allCases) { Text($0.label).tag($0) }
                }
                if let count = rule.count {
                    Stepper("\(count) occorrenze", value: Binding(
                        get: { count }, set: { rule.count = $0 }
                    ), in: 1...999)
                }
                if let until = rule.until {
                    DatePicker("Fino al", selection: Binding(
                        get: { until }, set: { rule.until = $0 }
                    ), displayedComponents: .date)
                }
            }
            Section("Anteprima") {
                Text(rule.summary()).font(.subheadline.weight(.medium))
                ForEach(RecurrencePreview.dates(rule: rule, start: start), id: \.self) { date in
                    Text(date.formatted(.dateTime.weekday(.wide).day().month().year().hour().minute()))
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var weekdayPicker: some View {
        let cal = Calendar.app
        let order = (0..<7).map { (cal.firstWeekday - 1 + $0) % 7 + 1 }
        return HStack {
            ForEach(order, id: \.self) { day in
                let on = rule.weekdays.contains(day)
                Button(cal.veryShortWeekdaySymbols[day - 1]) {
                    if on { rule.weekdays.removeAll { $0 == day } } else { rule.weekdays.append(day) }
                }
                .buttonStyle(.borderedProminent)
                .tint(on ? .accentColor : .gray.opacity(0.4))
            }
        }
    }
}

/// Logica pura dell'anteprima, testabile senza UI.
enum RecurrencePreview {
    static func dates(
        rule: RecurrenceRule, start: Date, count: Int = 5, calendar: Calendar = .app
    ) -> [Date] {
        rule.next(count, startingAt: start, after: start, calendar: calendar)
    }
}
