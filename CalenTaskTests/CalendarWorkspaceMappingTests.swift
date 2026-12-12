import Foundation
import Testing
@testable import CalenTask

@MainActor
struct CalendarWorkspaceMappingTests {
    @Test func mappedWorkspaceWinsOnlyIfStillValid() {
        let fallback = UUID(), work = UUID(), gone = UUID()
        let mapping = ["cal-a": work.uuidString, "cal-b": gone.uuidString, "cal-c": "non-uuid"]
        let valid: Set<UUID> = [fallback, work]
        func resolve(_ id: String?) -> UUID {
            CalendarSyncService.workspaceID(forCalendar: id, mapping: mapping, validIDs: valid, fallback: fallback)
        }
        #expect(resolve("cal-a") == work)
        #expect(resolve("cal-b") == fallback)
        #expect(resolve("cal-c") == fallback)
        #expect(resolve("cal-x") == fallback)
        #expect(resolve(nil) == fallback)
    }

    @Test func timedTasksExportOnlyWhenEnabled() {
        let key = CalendarSyncService.exportTimedTasksKey
        let old = UserDefaults.standard.object(forKey: key)
        defer { UserDefaults.standard.set(old, forKey: key) }

        UserDefaults.standard.set(false, forKey: key)
        #expect(!CalendarSyncService.isExportable(kind: .task, hasStart: true, allDay: false))
        UserDefaults.standard.set(true, forKey: key)
        #expect(CalendarSyncService.isExportable(kind: .task, hasStart: true, allDay: false))
        #expect(!CalendarSyncService.isExportable(kind: .task, hasStart: true, allDay: true))
        #expect(!CalendarSyncService.isExportable(kind: .task, hasStart: false, allDay: false))
        #expect(!CalendarSyncService.isExportable(kind: .reminder, hasStart: true, allDay: false))
        #expect(CalendarSyncService.isExportable(kind: .event, hasStart: true, allDay: false))
    }
}
