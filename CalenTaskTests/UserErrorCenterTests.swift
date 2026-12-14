import Foundation
import Testing
@testable import CalenTask

@MainActor
struct UserErrorCenterTests {
    @Test func segnalazioniRavvicinateUguali_siUniscono() {
        let center = UserErrorCenter()
        let t0 = Date(timeIntervalSince1970: 1_000)
        center.post("Errore", now: t0)
        let first = center.notice?.id
        center.post("Errore", now: t0.addingTimeInterval(1))
        #expect(center.notice?.id == first)
        center.post("Errore", now: t0.addingTimeInterval(5))
        #expect(center.notice?.id != first)
    }

    @Test func messaggioDiverso_sostituisceESiChiude() {
        let center = UserErrorCenter()
        center.post("A")
        center.post("B")
        #expect(center.notice?.message == "B")
        center.dismiss()
        #expect(center.notice == nil)
    }
}
