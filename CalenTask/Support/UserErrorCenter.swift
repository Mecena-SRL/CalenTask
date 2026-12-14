import Foundation
import Observation

/// #17 — Errore da mostrare all'utente (toast). `id` cambia a ogni segnalazione
/// così il timer del toast riparte.
struct UserErrorNotice: Identifiable, Equatable {
    let id = UUID()
    let message: String
}

/// #17 — Canale unico per gli errori che l'utente deve vedere (es. un
/// salvataggio fallito), oltre al log. Le segnalazioni ravvicinate dello
/// stesso messaggio vengono unite per non martellare l'interfaccia.
@MainActor
@Observable
final class UserErrorCenter {
    static let shared = UserErrorCenter()

    private(set) var notice: UserErrorNotice?
    private var lastPostedAt: Date = .distantPast

    /// Mostra `message`; stesso messaggio entro 3 s = ignorato.
    func post(_ message: String, now: Date = .now) {
        if let notice, notice.message == message, now.timeIntervalSince(lastPostedAt) < 3 {
            return
        }
        lastPostedAt = now
        notice = UserErrorNotice(message: message)
    }

    func dismiss() { notice = nil }

    /// Utilizzabile da qualunque contesto (anche non-MainActor).
    nonisolated static func report(_ message: String) {
        Task { @MainActor in shared.post(message) }
    }
}
