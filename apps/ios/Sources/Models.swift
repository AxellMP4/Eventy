import Foundation

struct Event: Identifiable, Codable, Hashable {
    var id = UUID()
    var slug = UUID()
    var name = ""
    var venue = ""
    var startsAt = Date.now.addingTimeInterval(86400)
    var endsAt = Date.now.addingTimeInterval(100800)
    var capacity: Int?
    var deadline: Date?
    var published = false
    var registrationOpen = false
    var archived = false
    var intro = ""
    var practical = ""
    var cover = ""
    var question = ""
    var askEmail = false
    var rsvp = false
    var maxExtra = 0
    var art = -1
    var hue = 0
    var motion = 0
    var ticketStyle = 0
    var ticketArt = -2
    var ticketRadius = 25
    var ticketTint = 0
    var ticketTilt = 2
    var ticketFoil = true
    var ticketLabel = ""
    var program = ""
    var mapPin = ""
    var invitationFx = true
    var look: Identity?
    var delegation:String?

    func draftCopy(now: Date = .now) -> Event {
        let start = startsAt > now ? startsAt : now.addingTimeInterval(86400)
        let duration = endsAt.timeIntervalSince(startsAt)
        return Event(name: String(name.prefix(92)) + " (copie)", venue: venue,
                     startsAt: start, endsAt: start.addingTimeInterval(duration),
                     capacity: capacity, intro: intro, practical: practical, cover: cover,
                     question: question, askEmail: askEmail, rsvp: rsvp, maxExtra: maxExtra,
                     art:art, hue:hue, motion:motion,
                     ticketStyle:ticketStyle, ticketArt:ticketArt, ticketRadius:ticketRadius,
                     ticketTint:ticketTint, ticketTilt:ticketTilt, ticketFoil:ticketFoil, ticketLabel:ticketLabel,program:program,mapPin:mapPin,invitationFx:invitationFx,look:look)
    }

    // Calendrier de l’événement, même lorsque l’iPhone change de fuseau.
    private static var paris: Calendar {
        var calendar = Calendar(identifier:.gregorian)
        calendar.timeZone = TimeZone(identifier:"Europe/Paris") ?? .current
        return calendar
    }
    var cleanupAt: Date { Self.paris.date(byAdding:.day,value:30,to:endsAt) ?? endsAt }
    var cleanupDate: String {
        cleanupAt.formatted(Date.FormatStyle(date:.long,time:.omitted,locale:Locale(identifier:"fr_FR"),timeZone:Self.paris.timeZone))
    }
    func needsReminder(at now:Date) -> Bool {
        now >= (Self.paris.date(byAdding:.day,value:-7,to:cleanupAt) ?? cleanupAt)
    }

    var canScan: Bool { published && !archived && endsAt > .now }
    var open: Bool { canScan && registrationOpen && (deadline ?? startsAt) > .now }
    var state: String {
        if archived { return "Archivé" }
        if !published { return "Brouillon" }
        if endsAt <= .now { return "Terminé" }
        return startsAt <= .now ? "En cours" : "À venir"
    }
}

enum Status: String, Codable, CaseIterable {
    case pending, accepted, declined, revoked
    var label: String {
        switch self {
        case .pending: "En attente"
        case .accepted: "Accepté"
        case .declined: "Refusé"
        case .revoked: "Révoqué"
        }
    }
}

struct OldTicket: Codable, Identifiable {
    let id: UUID
    let issuedAt: Date
    let revokedAt: Date
    let usedAt: Date?
}

struct Guest: Identifiable, Codable {
    var id = UUID()
    let eventId: UUID
    var firstName = ""
    var lastName = ""
    var phone = ""
    var status = Status.pending
    var submittedAt = Date.now
    var reviewedAt: Date?
    var ticketId: UUID?
    var usedAt: Date?
    var email: String?
    var prompt: String?
    var answer: String?
    var companions = 0
    var absent = false
    var badge = ""
    var tint = 0
    var shimmer = true
    var admitted,peak:Int?
    var outside:Bool?
    var arrived:Int {usedAt==nil ? 0:(peak ?? seats)}
    var remaining:Int {outside==true || usedAt==nil ? seats:max(0,seats-(admitted ?? seats))}
    var previousTickets: [OldTicket]?
    var seats: Int { absent ? 0 : companions + 1 }
    var statusLabel: String { absent ? "Absence signalée" : status.label }
    var name: String { firstName + " " + lastName }
}

struct Activity: Identifiable, Codable {
    var id = UUID()
    let eventId: UUID
    let targetId: UUID?
    let action: String
    var createdAt = Date.now
    var door, operatorCode, guest, cursorTime, assignee: String?
    var resolved: Bool?
    var label: String {
        if action == "incident_signal" { return "Intervention demandée" }
        if action == "incident_sync" { return "Passage à vérifier · réseau" }
        if action == "absent" { return "Absence signalée" }
        if let status = Status(rawValue: action) { return status.label }
        if action.hasPrefix("scan_") { return Entry.label(String(action.dropFirst(5))) }
        return ["guests_cleared":"Fiches supprimées après échéance","event_created":"Événement créé", "event_archived":"Événement archivé",
                "event_updated":"Événement modifié", "guest_added":"Invité ajouté",
                "guest_updated":"Fiche modifiée", "guest_deleted":"Fiche supprimée",
                "renewed":"Billet renouvelé"][action] ?? "Mise à jour"
    }
}

struct Snapshot: Codable, Sendable {
    var workspaceVersion: String?
    var events: [Event] = []
    var guests: [Guest] = []
    var activity: [Activity] = []

    func cleanupEvents(at now:Date) -> [Event] {
        let occupied = Set(guests.map(\.eventId))
        return events.filter { occupied.contains($0.id) && $0.needsReminder(at:now) }
            .sorted { $0.cleanupAt < $1.cleanupAt }
    }
}

struct Entry: Codable {
    let result: String
    var name: String?
    var seats: Int?
    var usedAt: Date?
    var remaining: Int?
    var vip: Bool?
    var previous: String?
    static func label(_ value: String) -> String {
        ["zone":"Zone non autorisée","overflow":"Places insuffisantes","uncertain":"Tentative déjà reçue · consultez le journal","exit":"Sortie enregistrée", "not_inside":"Aucune entrée en cours", "transfer":"Lien de transfert", "valid":"Accès autorisé", "already_used":"Déjà utilisé", "invalid":"Billet invalide",
         "revoked":"Billet révoqué", "wrong_event":"Mauvais événement",
         "event_closed":"Événement fermé"][value] ?? "Vérification impossible"
    }
}

struct Failure: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

@MainActor protocol Repository: AnyObject {
    func load() async throws -> Snapshot
    func save(_ event: Event, new: Bool) async throws -> UUID
    func save(_ guest: Guest, new: Bool) async throws
    func clearExpired(_ event:UUID, count:Int) async throws
    func remove(event: UUID, guest: UUID?) async throws
    func decide(_ guest: Guest, decision: String) async throws
    func check(_ token: String, event: UUID) async throws -> Entry
    func token(for guest: Guest) -> String?
}

extension String {
    var clean: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    var normalizedPhone: String {
        let value = filter { !" ().-".contains($0) }
        return value.count == 10 && value.first == "0" ? "+33" + value.dropFirst() : value
    }
}

extension Date {
    var eventyTime: String {
        formatted(.dateTime.day().month(.twoDigits).year().hour().minute().locale(Locale(identifier:"fr_FR")))
    }
}
