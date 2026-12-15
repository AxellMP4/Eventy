import SwiftUI

struct Overview: View {
    @Environment(Desk.self) private var desk
    @Environment(\.dismiss) private var dismiss
    @State private var creating = false

    var body: some View {
        let data = desk.data
        let people = data.guests
        let upcoming = data.events.filter { $0.published && !$0.archived && $0.startsAt > .now }
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Layout.gap) {
                    Text("Tous les événements, archives comprises. Une personne inscrite à deux événements compte deux fois.")
                        .font(.footnote).foregroundStyle(.secondary)
                    VStack(spacing: 12) {
                        row("Événements à venir", upcoming.count, "calendar", .ice)
                        Divider()
                        row("Invités acceptés", people.filter { $0.status == .accepted }.reduce(0) { $0 + $1.seats }, "person.2", .mint)
                        row("Demandes en attente", people.filter { $0.status == .pending }.count, "clock", .orange)
                        row("Absences signalées", people.filter { $0.absent }.count, "person.slash", .secondary)
                        row("Refus", people.filter { $0.status == .declined && !$0.absent }.count, "person.crop.circle.badge.xmark", .red)
                        row("Entrées enregistrées", people.filter { $0.usedAt != nil }.reduce(0) { $0 + $1.arrived }, "qrcode", .ice)
                    }.padding(18).panel()
                    Button { creating = true } label: {
                        Label("Créer un événement", systemImage: "plus").frame(maxWidth: .infinity)
                    }.buttonStyle(.borderedProminent).controlSize(.large).foregroundStyle(Color.ink)
                    if let selected = desk.event {
                        Button { dismiss() } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 5) {
                                    Text("Événement sélectionné").font(.caption).foregroundStyle(.secondary)
                                    Text(selected.name).font(.headline)
                                }
                                Spacer()
                                Image(systemName: "arrow.turn.down.left")
                            }.padding(16).panel()
                        }.buttonStyle(.plain)
                    }
                    Trend(people: people)
                    Text("Activité récente").font(.headline)
                    if data.activity.isEmpty { Text("Aucune activité pour le moment.").foregroundStyle(.secondary) }
                    ForEach(data.activity.sorted { $0.createdAt > $1.createdAt }.prefix(10)) { item in
                        VStack(alignment: .leading) {
                            if let event = data.events.first(where: { $0.id == item.eventId }) {
                                Text(event.name).font(.caption).foregroundStyle(Color.ice)
                            }
                            ActivityRow(item: item)
                        }.padding(14).panel()
                    }
                }.padding(Layout.margin)
            }
            .eventyPage("Tous les événements")
            .toolbar { Button("Fermer") { dismiss() } }
            .refreshable { await desk.refresh() }
            .sheet(isPresented: $creating) { EventEditor(event: Event(), new: true) }
        }
    }

    private func row(_ title: String, _ count: Int, _ icon: String, _ color: Color) -> some View {
        LabeledContent {
            Text(count, format: .number).font(.headline.monospacedDigit()).foregroundStyle(color)
        } label: {
            Label(title, systemImage: icon).foregroundStyle(.primary, color)
        }
    }
}
