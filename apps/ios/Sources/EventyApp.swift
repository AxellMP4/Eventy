import SwiftUI

@main
struct EventyApp: App {
    var body: some Scene {
        WindowGroup {
            ContentUnavailableView(
                "Espace organisateur",
                systemImage: "lock.fill",
                description: Text("La connexion privée reste à configurer pour cette version.")
            )
        }
    }
}

struct PendingGuest: Identifiable {
    let id: UUID
    let name: String
}

enum Decision: String, Identifiable {
    case accept = "accepted"
    case decline = "declined"

    var id: String { rawValue }
    var title: String { self == .accept ? "Accepter" : "Refuser" }
}

struct ReviewView: View {
    let event: String
    let guest: PendingGuest
    // Le contrôleur doit enregistrer le jeton en lieu sûr et actualiser la liste.
    let submit: @MainActor (UUID, Decision) async throws -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var choice: Decision?
    @State private var sending = false
    @State private var failed = false

    var body: some View {
        List {
            Section(event) {
                Text(guest.name).font(.title2.bold())
                Label("En attente", systemImage: "clock").foregroundStyle(.orange)
                Text("Aucun billet délivré.").foregroundStyle(.secondary)
            }
            Section {
                Button("Accepter et créer le billet") { choice = .accept }
                Button("Refuser", role: .destructive) { choice = .decline }
            }
            .disabled(sending)
            if sending { ProgressView("Validation en cours…") }
            if failed {
                Label("Décision non confirmée. Actualisez la liste avant de réessayer.",
                      systemImage: "exclamationmark.triangle")
            }
        }
        .navigationTitle("Demande")
        .confirmationDialog(
            "Confirmer la décision",
            isPresented: Binding(get: { choice != nil }, set: { if !$0 { choice = nil } }),
            titleVisibility: .visible,
            presenting: choice
        ) { decision in
            Button(decision.title, role: decision == .decline ? .destructive : nil) {
                sending = true
                failed = false
                Task {
                    defer { sending = false }
                    do {
                        try await submit(guest.id, decision)
                        dismiss()
                    } catch { failed = true }
                }
            }
            Button("Annuler", role: .cancel) {}
        } message: { _ in
            Text("\(guest.name) · \(event)")
        }
    }
}

#if DEBUG
#Preview("Décision · exemple fictif") {
    NavigationStack {
        ReviewView(event: "Nuit Bleue", guest: PendingGuest(id: UUID(), name: "Camille Martin")) { _, _ in
            throw URLError(.notConnectedToInternet)
        }
    }
    .preferredColorScheme(.dark)
}
#endif
