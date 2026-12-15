#if DEBUG
import Foundation

// Le simulateur n’utilise ni compte, ni réseau, ni trousseau.
@MainActor final class Demo: Repository {
    private var data = Snapshot()
    private var codes: [String: UUID] = [:]
    init() {
        let e = Event(name: "Nuit Bleue", venue: "Le Belvédère, Paris", startsAt: .now.addingTimeInterval(-2400),
                      endsAt: .now.addingTimeInterval(10800), capacity: 24,
                      deadline: .now.addingTimeInterval(3600), published: true, registrationOpen: true, ticketStyle:18, ticketArt:39, ticketLabel:"Porte B · Fosse")
        data.events = [e, Event(name: "Jardin d’été", venue: "Terrasse du musée", capacity: 60)]
        for (i, person) in ["Camille Martin","Noé Simon","Jade Roy","Mila Garcia","Lucas Petit","Sofia Bernard","Lou Lopez","Tom Noel"].enumerated() {
            let days = [0,0,0,1,2,2,4,5][i]
            let day = Calendar.current.date(byAdding:.day,value:-days,to:.now) ?? .now
            let parts = person.components(separatedBy: " ")
            let g = Guest(eventId: e.id, firstName: parts[0], lastName: parts[1], phone: "+3363998000\(i)",
                          status: i < 2 ? .pending : .accepted, submittedAt: day.addingTimeInterval(-Double(i+1)*360),
                          ticketId: i < 2 ? nil : UUID(), usedAt: i > 5 ? .now : nil)
            data.guests.append(g)
            if let id = g.ticketId { codes["DEMO-\(id)"] = id }
            data.activity.append(Activity(eventId:e.id, targetId:g.id, action:g.status.rawValue, createdAt:g.submittedAt))
        }
    }
    func load() -> Snapshot { data }
    func save(_ event: Event, new: Bool) throws -> UUID {
        if let limit = event.capacity, data.guests.filter({$0.eventId == event.id && $0.status == .accepted}).count > limit {
            throw Failure("La capacité est inférieure au nombre d’invités acceptés.")
        }
        data.events.removeAll { $0.id == event.id }
        data.events.append(event)
        data.events.sort { $0.startsAt < $1.startsAt }
        record(event.id,event.id,new ? "event_created" : "event_updated")
        return event.id
    }
    func save(_ guest: Guest, new: Bool) throws {
        if data.guests.contains(where: {$0.eventId == guest.eventId && $0.id != guest.id && $0.phone == guest.phone}) {
            throw Failure("Ce numéro est déjà inscrit.")
        }
        data.guests.removeAll { $0.id == guest.id }
        data.guests.insert(guest,at:0)
        record(guest.eventId,guest.id,new ? "guest_added" : "guest_updated")
    }
    func clearExpired(_ event:UUID, count:Int) throws {
        guard data.events.contains(where: { $0.id == event && $0.cleanupAt <= .now }),
              data.guests.filter({ $0.eventId == event }).count == count else { throw Failure("Liste modifiée.") }
        data.guests.removeAll { $0.eventId == event }
        data.activity.removeAll { $0.eventId == event && $0.targetId != nil }
        record(event,nil,"guests_cleared")
    }
    func remove(event: UUID, guest: UUID?) {
        if let guest {
            data.guests.removeAll { $0.id == guest }
            record(event,guest,"guest_deleted")
        } else {
            data.events.removeAll { $0.id == event }
            data.guests.removeAll { $0.eventId == event }
            data.activity.removeAll { $0.eventId == event }
        }
    }
    func decide(_ guest: Guest, decision: String) throws {
        guard let i = data.guests.firstIndex(where: { $0.id == guest.id }) else { throw Failure("Fiche absente.") }
        if decision == "accepted", let cap = data.events.first(where: {$0.id == guest.eventId})?.capacity,
           data.guests.filter({ $0.eventId == guest.eventId && $0.status == .accepted }).count >= cap {
            throw Failure("Toutes les places sont prises.")
        }
        let status = Status(rawValue: decision) ?? .accepted
        data.guests[i].status = status
        data.guests[i].reviewedAt = .now
        data.guests[i].ticketId = nil
        if status == .accepted {
            let id = UUID()
            data.guests[i].ticketId = id
            codes["DEMO-\(id)"] = id
        }
        record(guest.eventId,guest.id,decision == "renew" ? "renewed" : decision)
    }
    func check(_ token: String, event: UUID) -> Entry {
        let id = codes[token]
        var entry = Entry(result: id == nil ? "invalid" : "revoked")
        if let id, let i = data.guests.firstIndex(where: {$0.ticketId == id}) {
            let g = data.guests[i]
            if g.eventId != event { entry = Entry(result:"wrong_event") }
            else {
                data.guests[i].usedAt = g.usedAt ?? .now
                entry = Entry(result:g.usedAt == nil ? "valid" : "already_used",name:g.name,usedAt:data.guests[i].usedAt)
            }
        }
        record(event,id,"scan_"+entry.result)
        return entry
    }
    func token(for guest: Guest) -> String? { guest.ticketId.map { "DEMO-\($0)" } }
    private func record(_ event: UUID, _ id: UUID?, _ action: String) {
        data.activity.insert(Activity(eventId:event,targetId:id,action:action),at:0)
    }
}
#endif
