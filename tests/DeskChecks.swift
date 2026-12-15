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
        let copy = first.draftCopy()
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

        let expired = await desk.change { throw SessionExpired() }
        precondition(!expired && desk.expired && !desk.busy)
        print("OK · Expiration de session pendant une opération")
    }
}
