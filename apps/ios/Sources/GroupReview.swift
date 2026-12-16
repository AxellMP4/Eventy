import SwiftUI

struct GroupReview: View {
    @Environment(Desk.self) private var desk
    @Environment(\.dismiss) private var dismiss
    let eventID: UUID
    @State private var selected = Set<UUID>()
    @State private var decision: String?
    @State private var result: String?
    @State private var group=""
    @State private var running = false

    private var pending: [Guest] {
        desk.data.guests.filter { $0.eventId == eventID && $0.status == .pending && (group.isEmpty || $0.badge==group) }
            .sorted { $0.submittedAt < $1.submittedAt }
    }
    private var chosen: [Guest] { pending.filter { selected.contains($0.id) } }
    var body: some View {
        NavigationStack {
            List {
                if let event = desk.data.events.first(where: { $0.id == eventID && !$0.archived }) {
                    Section {
                        Text(event.name).font(.headline)
                        Text("Jusqu’à 25 demandes à la fois, par ordre d’arrivée. Aucun SMS automatique.").font(.footnote)
                        if let result { Text(result).foregroundStyle(Color.ice) }
                    }
                    Picker("Groupe",selection:$group) {
                        Text("Tous").tag("")
                        ForEach(Set(desk.people.map(\.badge).filter{!$0.isEmpty}).sorted(),id:\.self){Text($0)}
                    }.disabled(running).onChange(of:group){selected=[]}
                    Section("En attente") {
                        if pending.isEmpty { Text("Aucune demande en attente") }
                        ForEach(pending) { guest in
                            let checked = selected.contains(guest.id)
                            Button {
                                if checked { selected.remove(guest.id) } else { selected.insert(guest.id) }
                            } label: {
                                Label(guest.name + " · " + String(guest.seats) + (guest.seats == 1 ? " place" : " places"),
                                      systemImage: checked ? "checkmark.circle.fill" : "circle")
                            }.disabled(!checked && selected.count >= 25)
                                .accessibilityAddTraits(checked ? .isSelected : [])
                        }
                    }
                } else { Text("Événement indisponible") }
            }
            .navigationTitle("Traiter les demandes").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Fermer") { dismiss() } }
            .safeAreaInset(edge:.bottom) {
                if !chosen.isEmpty && desk.event?.id == eventID && desk.event?.archived == false {
                    VStack {
                        Text("Sélection · \(chosen.count) demandes · \(chosen.reduce(0) { $0 + $1.seats }) places").font(.subheadline)
                        HStack {
                            Button("Refuser",role:.destructive) { decision = "declined" }
                            Button("Accepter") { decision = "accepted" }.buttonStyle(.borderedProminent)
                        }.buttonStyle(.bordered).disabled(desk.stale)
                    }.padding().frame(maxWidth:.infinity).background(.bar)
                    .confirmationDialog("Confirmer pour la sélection ?",isPresented:Binding(get:{ decision != nil },set:{ if !$0 { decision = nil } }),
                                        titleVisibility:.visible,presenting:decision) { action in
                        Button(action == "accepted" ? "Accepter et créer les billets" : "Refuser les demandes",
                               role:action == "accepted" ? nil : .destructive) {
                            let batch = chosen
                            Task { await process(batch,action) }
                        }
                    } message: { _ in
                        Text("Les décisions sont enregistrées une à une. En cas d’erreur, les décisions précédentes sont conservées.")
                    }
                }
            }
            .disabled(running || desk.busy)
            .overlay { if running { ProgressView("Enregistrement…").padding().background(.regularMaterial,in:RoundedRectangle(cornerRadius:16)) } }
        }.interactiveDismissDisabled(running)
    }

    private func process(_ batch: [Guest], _ action: String) async {
        guard !running, !batch.isEmpty, batch.count <= 25 else { return }
        running = true
        defer { running = false }
        var done = 0
        let success = await desk.change {
            for guest in batch {
                guard desk.activeID == eventID else { throw Failure("L’événement a changé.") }
                try await desk.source.decide(guest,decision:action)
                selected.remove(guest.id)
                done += 1
            }
        }
        let issue = desk.message
        desk.message = nil
        if !success { await desk.refresh() }
        result = "\(done) sur \(batch.count) traitées. " + (issue ?? "")
    }
}
