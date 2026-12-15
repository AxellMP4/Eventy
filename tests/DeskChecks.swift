import Foundation

@main
struct DeskChecks {
    @MainActor static func main() async throws {
        let demo = Demo()
        let desk = Desk(demo, demo: true)
        await desk.refresh()
        guard var first = desk.event else { fatalError("Événement manquant") }
        first.maxExtra = 3
        first.question = "Votre morceau préféré ?"
        first.art = 18
        first.hue = 60
        first.motion = 2
        let copy = first.draftCopy()
        precondition(copy.art == 18 && copy.hue == 60 && copy.motion == 2)
        precondition(copy.id != first.id && copy.slug != first.slug)
        precondition(!copy.open && !copy.published && copy.question == first.question && copy.maxExtra == 3)
        print("OK · Copie personnalisée privée avec un nouveau lien")

        let initialCount = desk.people.count
        let saved = await desk.change { _ = try demo.save(copy, new:true) }
        precondition(saved)
        desk.select(copy.id)
        precondition(desk.people.isEmpty)
        desk.select(first.id)
        precondition(desk.people.count == initialCount)
        print("OK · Isolation des listes à la sélection")

        let failed = await desk.change { throw URLError(.notConnectedToInternet) }
        precondition(!failed && desk.stale && !desk.busy)
        await desk.refresh()
        precondition(!desk.stale && desk.people.count == initialCount)
        print("OK · Coupure puis reprise")

        var large = Snapshot(events: [first,copy])
        large.guests = (0..<5000).map { Guest(eventId: $0.isMultiple(of:2) ? first.id : copy.id) }
        desk.apply(large)
        precondition(desk.count(.pending) == 2500)
        print("OK · Filtrage de 5 000 fiches en mémoire")

        let history = MessageHistory(localOnly:true)
        let id = large.guests[0].id
        for _ in 0..<501 { history.record(.prepared, guest:UUID()) }
        history.record(.prepared, guest:id)
        history.record(.cancelled, guest:id)
        precondition(history.receipts.count == 500)
        history.keep([id])
        let data = try JSONEncoder().encode(history.receipts)
        let receipts = try JSONDecoder().decode([MessageReceipt].self, from:data)
        precondition(receipts.map(\.status) == [.cancelled,.prepared])
        history.keep([])
        precondition(history.receipts.isEmpty)
        print("OK · Préparation et annulation simulées, limite de 500 traces et purge")

        large.guests[0].badge = "Presse"
        large.guests[0].tint = 3
        large.guests[0].shimmer = false
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let restored = try decoder.decode(Snapshot.self, from:encoder.encode(large))
        let person = restored.guests[0]
        precondition(person.id == id && person.tint == 3 && !person.shimmer && person.badge == "Presse")
        precondition(person.ticketId == nil && person.status == .pending)
        precondition(restored.guests.count == 5000 && restored.events[0].art == 18)
        print("OK · Relecture de 5 000 fiches avec badge et couverture")

        var archive = first
        archive.archived = true
        let iso = ISO8601DateFormatter()
        archive.endsAt = iso.date(from:"2027-03-01T22:30:00Z")!
        let due = iso.date(from:"2027-03-31T21:30:00Z")!
        let alert = iso.date(from:"2027-03-24T22:30:00Z")!
        precondition(archive.cleanupAt == due && !archive.cleanupDate.isEmpty)
        var reminder = Snapshot(events:[archive],guests:[person])
        precondition(reminder.cleanupEvents(at:alert.addingTimeInterval(-1)).isEmpty)
        precondition(reminder.cleanupEvents(at:alert) == [archive])
        precondition(reminder.cleanupEvents(at:due.addingTimeInterval(3600)) == [archive])
        precondition(reminder.guests.count == 1)
        reminder.guests = []
        precondition(reminder.cleanupEvents(at:due).isEmpty)
        print("OK · Rappel à J+23, échéance à J+30, archive et passage à l’heure d’été")

        let expired = await desk.change { throw SessionExpired() }
        precondition(!expired && desk.expired && !desk.busy)
        print("OK · Expiration de session pendant une opération")
    }
}
