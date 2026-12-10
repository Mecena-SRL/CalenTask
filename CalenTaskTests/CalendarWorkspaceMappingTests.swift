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
}
