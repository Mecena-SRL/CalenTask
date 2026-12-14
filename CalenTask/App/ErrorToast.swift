import SwiftUI

/// #17 — Toast d'errore: compare in alto quando un salvataggio fallisce,
/// sparisce da solo dopo qualche secondo.
struct ErrorToast: View {
    let notice: UserErrorNotice
    let onDismiss: () -> Void

    static let visibleFor: Duration = .seconds(6)

    var body: some View {
        HStack(spacing: DS.m) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            Text(notice.message)
                .font(.dsMeta)
                .lineLimit(2)
            Spacer(minLength: DS.s)
            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.dsCaption)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Chiudi")
        }
        .padding(.horizontal, DS.l)
        .padding(.vertical, DS.m)
        .frame(maxWidth: 480)
        .background(.regularMaterial, in: Capsule())
        .overlay { Capsule().strokeBorder(DSColor.hairline) }
        .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
        .padding(.horizontal, DS.l)
        .padding(.top, DS.m)
        .transition(.move(edge: .top).combined(with: .opacity))
        .accessibilityElement(children: .combine)
        .task(id: notice.id) {
            do {
                try await Task.sleep(for: Self.visibleFor)
            } catch {
                return
            }
            onDismiss()
        }
    }
}
