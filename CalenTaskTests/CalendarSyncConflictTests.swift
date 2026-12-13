import Testing
import Foundation
@testable import CalenTask

@MainActor
struct CalendarSyncConflictTests {
    private let sync = Date(timeIntervalSince1970: 1_000)

    @Test func conflittoSoloSeEntrambeCambiateDopoLaSync() {
        let after = sync.addingTimeInterval(10), before = sync.addingTimeInterval(-10)
        #expect(CalendarSyncService.isConflict(localUpdatedAt: after, remoteStamp: after, lastSync: sync))
        #expect(!CalendarSyncService.isConflict(localUpdatedAt: before, remoteStamp: after, lastSync: sync))
        #expect(!CalendarSyncService.isConflict(localUpdatedAt: after, remoteStamp: before, lastSync: sync))
        #expect(!CalendarSyncService.isConflict(localUpdatedAt: after, remoteStamp: after, lastSync: nil))
    }
}
