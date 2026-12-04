import Foundation
import SwiftData

// Single funnel for task mutations: every change bumps updatedAt
// and keeps scheduled notifications in sync.
extension TodoTask {
    @MainActor
    func toggleDone() {
        setStatus(isDone ? .todo : .done)
    }

    /// Status changes go through here so automations can react (D31).
    @MainActor
    func setStatus(_ newStatus: TaskStatus) {
        guard status != newStatus else { return }
        // #8 — la prossima occorrenza nasce da QUALSIASI completamento
        // (menu Stato, Kanban, pannello Oggi…), non solo dal checkbox.
        if newStatus == .done, hasRecurrence {
            spawnNextOccurrence()
        }
        status = newStatus
        completedAt = newStatus == .done ? .now : nil
        touch()
        if let context = modelContext {
            AutomationEngine.taskChangedStatus(self, in: context)
        }
    }

    @MainActor
    func softDelete() {
        deletedAt = .now
        touch()
    }

    /// Soft-deletes the whole subtree. Deleting a phase takes its children
    /// with it (coherent with the unified tree — see Progettazione/04).
    @MainActor
    func softDeleteSubtree() {
        for child in liveSubtasks {
            child.softDeleteSubtree()
        }
        softDelete()
    }

    @MainActor
    func setDue(_ date: Date?) {
        dueAt = date
        touch()
    }

    /// Inizio e fine restano in ordine: spostare l'inizio oltre la fine si
    /// porta dietro la fine (stessa durata). Un intervallo rovesciato
    /// (fine prima dell'inizio) mandava in crash l'agenda del giorno.
    @MainActor
    func setStart(_ date: Date?) {
        guard startAt != date else { return }
        let previousStart = startAt
        startAt = date
        if let date, let end = endAt, end < date {
            let duration = previousStart.map { end.timeIntervalSince($0) } ?? 0
            endAt = date.addingTimeInterval(max(0, duration))
        }
        touch()
    }

    /// Una fine prima dell'inizio si ferma all'inizio.
    @MainActor
    func setEnd(_ date: Date?) {
        let clamped = Self.orderedEnd(date, start: startAt)
        guard endAt != clamped else { return }
        endAt = clamped
        touch()
    }

    /// La fine mai prima dell'inizio (nil resta nil).
    nonisolated static func orderedEnd(_ end: Date?, start: Date?) -> Date? {
        guard let end, let start else { return end }
        return max(end, start)
    }

    /// A3 (audit account): riallinea `workspaceID` al progetto scelto, così
    /// l'invariante task/progetto/spazio non si rompe silenziosamente anche
    /// se un chiamante futuro offrisse un progetto di un altro spazio (oggi i
    /// picker restano nello stesso spazio). Non normalizza ancora il
    /// sottoalbero (sotto-attività, tag, allegati) — trasferimento vero tra
    /// spazi resta un intervento futuro (vedi [[28 - Audit account e collaborazione]]).
    @MainActor
    func move(to project: Project?, parent: TodoTask? = nil) {
        self.project = project
        self.parentTask = parent
        if let project { workspaceID = project.workspaceID }
        touch()
    }

    /// Moves the task along the project pipeline (D29). The automation
    /// engine listens to this transition (D31).
    @MainActor
    func move(toStage stage: WorkflowStage?) {
        guard stageID != stage?.id else { return }
        stageID = stage?.id
        touch()
        if let stage, let context = modelContext {
            AutomationEngine.taskEnteredStage(self, stage: stage, in: context)
        }
    }

    /// Bumps updatedAt, re-syncs notifications and propagates synced events
    /// to the system calendar. The single funnel for every task change.
    @MainActor
    func touch() {
        updatedAt = .now
        NotificationService.shared.sync(task: self)
        CalendarSyncService.shared.pushIfNeeded(task: self)
    }

    // MARK: Recurrence

    /// #20 — Imposta (o rimuove) la regola di ricorrenza avanzata tenendo
    /// allineati i campi della ricorrenza semplice. Non tocca nulla se invariata.
    @MainActor
    func setRecurrenceRule(_ rule: RecurrenceRule?) {
        guard rule != recurrenceRule else { return }
        recurrenceRule = rule
        if let rule {
            recurrenceFrequency = rule.frequency
            recurrenceInterval = max(1, rule.interval)
            recurrenceEndAt = rule.until
        } else {
            recurrenceFrequency = nil
            recurrenceInterval = 0
            recurrenceEndAt = nil
        }
        touch()
    }

    /// On completion of a recurring item, create the next occurrence.
    /// `.fixed` advances from the scheduled date; `.afterCompletion` from now.
    @MainActor
    func spawnNextOccurrence() {
        guard let frequency = recurrenceFrequency, let context = modelContext else { return }
        let calendar = Calendar.app
        // #8 — l'ancora è la data di riferimento della PRIMA occorrenza; se
        // la serie è stata spostata a mano a un altro giorno, riparte da lì.
        let seriesAnchor = Self.effectiveAnchor(
            recurrenceAnchorAt, reference: dueAt ?? startAt,
            frequency: frequency, calendar: calendar
        )

        func next(from date: Date?, anchored: Bool) -> Date? {
            let anchor: Date
            switch recurrenceMode {
            case .fixed:
                anchor = date ?? .now
            case .afterCompletion:
                // Keep the time-of-day of the original schedule, advance from today.
                let reference = date ?? .now
                let time = calendar.dateComponents([.hour, .minute], from: reference)
                anchor = calendar.date(
                    bySettingHour: time.hour ?? 9, minute: time.minute ?? 0, second: 0, of: .now
                ) ?? .now
            }
            let result = calendar.date(
                byAdding: frequency.calendarComponent, value: max(1, recurrenceInterval), to: anchor
            )
            guard anchored, recurrenceMode == .fixed,
                  let result, let date, let seriesAnchor
            else { return result }
            return Self.restoringAnchorDay(
                result, previous: date, anchor: seriesAnchor, frequency: frequency, calendar: calendar
            )
        }

        // L'ancora vale per la data di riferimento (scadenza, se c'è).
        var nextDue = next(from: dueAt, anchored: true)
        var nextStart = next(from: startAt, anchored: dueAt == nil)
        // Senza la data, `next` riparte da adesso: il riferimento è solo quella esistente.
        var reference: Date? { dueAt != nil ? nextDue : nextStart }
        // #8 — `.fixed` completata in ritardo: salta alle occorrenze già
        // passate e riparte dalla prima da oggi in poi.
        if recurrenceMode == .fixed {
            let today = calendar.startOfDay(for: .now)
            for _ in 0..<1_000 {
                guard let date = reference, date < today else { break }
                nextDue = next(from: nextDue, anchored: true)
                nextStart = next(from: nextStart, anchored: dueAt == nil)
            }
        }
        if let recurrenceEndAt {
            guard (reference ?? .distantFuture) <= recurrenceEndAt else { return }
        }
        // #8 — con entrambe le date l'inizio segue la scadenza (stessa
        // distanza in giorni, stesso orario): non scivola a fine mese.
        if let startAt, let dueAt, let nextDue {
            nextStart = Self.start(following: nextDue, start: startAt, due: dueAt, calendar: calendar)
        }
        let plannedDue = dueAt == nil ? nil : nextDue
        let plannedStart = startAt == nil ? nil : nextStart
        // #8 — completa → riapri → ricompleta non duplica: se la prossima
        // occorrenza esiste già (viva e aperta), non se ne crea un'altra.
        guard !nextOccurrenceExists(due: plannedDue, start: plannedStart, in: context) else {
            return
        }

        let nextTask = TodoTask(
            workspaceID: workspaceID,
            title: title,
            notes: notes,
            kind: kind,
            priority: priority,
            startAt: plannedStart,
            endAt: shiftedEnd(nextStart: nextStart),
            dueAt: plannedDue,
            remindAt: shiftedRemind(nextDue: nextDue, nextStart: nextStart, calendar: calendar),
            allDay: allDay,
            timeZoneID: timeZoneID,
            locationName: locationName,
            videoCallURLString: videoCallURLString,
            attendees: attendees,
            alertOffsetsMinutes: alertOffsetsMinutes,
            assigneeID: assigneeID,
            isClaimable: isClaimable,
            sortOrder: sortOrder,
            createdByID: createdByID
        )
        nextTask.recurrenceFrequencyRaw = recurrenceFrequencyRaw
        nextTask.recurrenceInterval = recurrenceInterval
        nextTask.recurrenceModeRaw = recurrenceModeRaw
        nextTask.recurrenceEndAt = recurrenceEndAt
        nextTask.recurrenceAnchorAt = seriesAnchor
        // #8 — la serie non perde pezzi: colore, viaggio, fase della
        // pipeline e tag seguono l'occorrenza successiva.
        nextTask.colorHex = colorHex
        nextTask.travelMinutes = travelMinutes
        nextTask.stageID = stageID
        context.insert(nextTask)
        nextTask.project = project
        nextTask.parentTask = parentTask
        nextTask.tags = tags
        NotificationService.shared.sync(task: nextTask)
    }

    /// #8 — L'ancora della serie resta valida finché la data di riferimento
    /// corrente è quella che l'ancora prevede (lo stesso giorno, o l'ultimo
    /// del mese se il mese è più corto; per le annuali anche lo stesso mese).
    /// Se la serie è stata spostata a mano a un altro giorno, l'ancora
    /// diventa la data corrente: 31/03 spostata al 30 → 30/04, 30/05…
    nonisolated static func effectiveAnchor(
        _ anchor: Date?, reference: Date?,
        frequency: RecurrenceFrequency, calendar: Calendar
    ) -> Date? {
        guard let anchor, let reference else { return anchor ?? reference }
        guard frequency == .monthly || frequency == .yearly else { return anchor }
        let anchorParts = calendar.dateComponents([.month, .day], from: anchor)
        let referenceParts = calendar.dateComponents([.month, .day], from: reference)
        guard let anchorDay = anchorParts.day, let referenceDay = referenceParts.day,
              let monthDays = calendar.range(of: .day, in: .month, for: reference)
        else { return anchor }
        let expectedDay = min(anchorDay, monthDays.upperBound - 1)
        let sameMonth = frequency == .monthly || anchorParts.month == referenceParts.month
        return referenceDay == expectedDay && sameMonth ? anchor : reference
    }

    /// #8 — Il nuovo inizio a partire dalla nuova scadenza: stessa distanza
    /// in giorni di calendario e stesso orario dell'inizio originale (anche
    /// a cavallo dell'ora legale).
    nonisolated static func start(
        following nextDue: Date, start: Date, due: Date, calendar: Calendar
    ) -> Date? {
        let gap = calendar.dateComponents(
            [.day], from: calendar.startOfDay(for: due), to: calendar.startOfDay(for: start)
        ).day ?? 0
        let time = calendar.dateComponents([.hour, .minute, .second], from: start)
        guard let day = calendar.date(byAdding: .day, value: gap, to: calendar.startOfDay(for: nextDue))
        else { return nil }
        return calendar.date(
            bySettingHour: time.hour ?? 0, minute: time.minute ?? 0, second: time.second ?? 0, of: day
        )
    }

    /// #8 — Le ricorrenze mensili/annuali non scivolano a fine mese: se la
    /// data precedente era stata schiacciata sull'ultimo giorno del mese
    /// (31/01 → 28/02), la successiva torna al giorno dell'ancora (→ 31/03).
    /// Una data spostata a mano a metà mese resta dov'è.
    nonisolated static func restoringAnchorDay(
        _ next: Date, previous: Date, anchor: Date,
        frequency: RecurrenceFrequency, calendar: Calendar
    ) -> Date {
        guard frequency == .monthly || frequency == .yearly else { return next }
        let anchorDay = calendar.component(.day, from: anchor)
        let previousDay = calendar.component(.day, from: previous)
        guard previousDay < anchorDay,
              let previousMonth = calendar.range(of: .day, in: .month, for: previous),
              previousDay == previousMonth.upperBound - 1,
              let nextMonth = calendar.range(of: .day, in: .month, for: next)
        else { return next }
        let targetDay = min(anchorDay, nextMonth.upperBound - 1)
        let nextDay = calendar.component(.day, from: next)
        return calendar.date(byAdding: .day, value: targetDay - nextDay, to: next) ?? next
    }

    private func nextOccurrenceExists(due: Date?, start: Date?, in context: ModelContext) -> Bool {
        let title = self.title
        let frequencyRaw = recurrenceFrequencyRaw
        let doneRaw = TaskStatus.done.rawValue
        let ownID = id
        let descriptor = FetchDescriptor<TodoTask>(predicate: #Predicate {
            $0.title == title && $0.deletedAt == nil && $0.statusRaw != doneRaw
                && $0.recurrenceFrequencyRaw == frequencyRaw && $0.id != ownID
        })
        let candidates = context.fetchOrLog(descriptor)
        let projectID = project?.id
        return candidates.contains {
            $0.dueAt == due && $0.startAt == start && $0.project?.id == projectID
        }
    }

    /// Preserves the event duration when the series advances.
    private func shiftedEnd(nextStart: Date?) -> Date? {
        guard let startAt, let endAt, let nextStart else { return nil }
        return nextStart.addingTimeInterval(endAt.timeIntervalSince(startAt))
    }

    /// Preserves the reminder's offset relative to its anchor date.
    private func shiftedRemind(nextDue: Date?, nextStart: Date?, calendar: Calendar) -> Date? {
        guard let remindAt, let frequency = recurrenceFrequency else { return nil }
        // #8 — stesso anticipo rispetto alla data di riferimento: vale anche
        // per "dopo il completamento", che riparte da oggi (prima il
        // promemoria avanzava dalla vecchia data e poteva finire nel passato).
        if let anchor = dueAt ?? startAt, let nextAnchor = dueAt != nil ? nextDue : nextStart {
            return nextAnchor.addingTimeInterval(remindAt.timeIntervalSince(anchor))
        }
        return calendar.date(
            byAdding: frequency.calendarComponent, value: max(1, recurrenceInterval), to: remindAt
        )
    }
}
