import Foundation
import os
import SwiftData
import WidgetKit
#if os(macOS)
import Security
#endif

/// Bridge to the widget (D11/M7): the app serializes a small JSON snapshot
/// of today into the App Group container; the widget only decodes it.
/// No SwiftData in the extension — fast, robust, no shared-store headaches.
///
/// ⚠️ `WidgetSnapshot` is duplicated in Widget/Widget.swift (separate target,
/// no shared module). Keep the two definitions in sync.
struct WidgetSnapshot: Codable {
    struct Item: Codable, Identifiable {
        var id: UUID
        var title: String
        var timeLabel: String?
        var colorHex: String?
        var isEvent: Bool
        var isDone: Bool
    }

    var generatedAt: Date
    var dayLabel: String
    var items: [Item]
    /// #14 — agenda di domani: dopo mezzanotte il widget la mostra come "oggi".
    var tomorrowItems: [Item]?
    var overdueCount: Int
    var inboxCount: Int
}

@MainActor
enum WidgetBridge {
    static let appGroupID = "group.it.mecena.CalenTask"
    static let snapshotFilename = "widget-snapshot.json"

    static var snapshotURL: URL? {
        guard hasAppGroupAccess else { return nil }
        return FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: appGroupID)?
            .appendingPathComponent(snapshotFilename)
    }

    /// Build senza l'App Group (DMG firmato ad-hoc): niente widget, e il
    /// contenitore del gruppo non si tocca. Su macOS toccarlo comunque apre,
    /// all'avvio, il permesso di sistema "accedere ai dati di altre app".
    private static let hasAppGroupAccess: Bool = {
        #if os(macOS)
        guard let task = SecTaskCreateFromSelf(nil),
              let value = SecTaskCopyValueForEntitlement(
                  task, "com.apple.security.application-groups" as CFString, nil
              )
        else { return false }
        return (value as? [String])?.contains(appGroupID) ?? false
        #else
        return true
        #endif
    }()

    /// Rebuilds today's snapshot and pokes WidgetKit. Cheap — call freely
    /// on launch and when the scene goes to the background.
    static func refresh(in context: ModelContext) {
        guard let url = snapshotURL else { return }
        do {
            let snapshot = try makeSnapshot(in: context, now: .now)
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            try encoder.encode(snapshot).write(to: url, options: .atomic)
            WidgetCenter.shared.reloadAllTimelines()
        } catch {
            // Never let widget plumbing break the app.
            Log.app.error("WidgetBridge refresh failed: \(String(describing: error), privacy: .public)")
        }
    }

    /// Internal (non private) per i test (#19): `now` è iniettabile.
    static func makeSnapshot(in context: ModelContext, now: Date) throws -> WidgetSnapshot {
        let calendar = Calendar.app
        let today = now.startOfDay

        let open = try context.fetch(FetchDescriptor(predicate: TodoTask.openPredicate))
        let inbox = try context.fetchCount(FetchDescriptor(predicate: TodoTask.inboxPredicate))

        func agenda(for day: Date) -> [WidgetSnapshot.Item] {
            open
                .filter { task in
                    let dates = [task.startAt, task.dueAt, task.remindAt].compactMap(\.self)
                    return dates.contains { calendar.isDate($0, inSameDayAs: day) }
                }
                .sorted { agendaDate($0) < agendaDate($1) }
                .prefix(8)
                .map { task in
                    WidgetSnapshot.Item(
                        id: task.id,
                        title: task.title,
                        timeLabel: timeLabel(for: task),
                        colorHex: task.project?.colorHex,
                        isEvent: task.kind == .event,
                        isDone: task.isDone
                    )
                }
        }

        let overdue = open.filter { task in
            guard let dueAt = task.dueAt else { return false }
            return dueAt < today
        }
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) ?? today

        return WidgetSnapshot(
            generatedAt: now,
            dayLabel: today.formatted(.dateTime.weekday(.wide).day().month(.wide)),
            items: agenda(for: today),
            tomorrowItems: agenda(for: tomorrow),
            overdueCount: overdue.count,
            inboxCount: inbox
        )
    }

    private static func agendaDate(_ task: TodoTask) -> Date {
        task.startAt ?? task.remindAt ?? task.dueAt ?? .distantFuture
    }

    private static func timeLabel(for task: TodoTask) -> String? {
        if task.allDay { return "Tutto il giorno" }
        return (task.startAt ?? task.remindAt)?.dsTimeLabel
    }
}
