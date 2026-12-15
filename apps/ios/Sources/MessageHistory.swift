import Foundation

// Local composition receipts only. No phone number, QR token, message text or delivery claim.
struct MessageReceipt: Codable, Identifiable {
    enum Status: String, Codable {
        case prepared = "SMS préparé"
        case cancelled = "Envoi annulé"
        case sent = "Envoi signalé par Messages"
        case failed = "Échec de l’envoi"
    }
    var id = UUID()
    let guest: UUID
    var ticket: UUID? = nil
    let date: Date
    let status: Status
}

@MainActor @Observable
final class MessageHistory {
    private let file: URL?
    private(set) var receipts: [MessageReceipt] = []
    private(set) var saveFailed = false
    var latestByTicket: [UUID:MessageReceipt.Status] {
        var index: [UUID:MessageReceipt.Status] = [:]
        for receipt in receipts {
            if let id=receipt.ticket,index[id]==nil {index[id]=receipt.status}
        }
        return index
    }

    init(localOnly: Bool, rehearsal: Bool = false) {
        file = localOnly ? nil : URL.applicationSupportDirectory.appending(path: rehearsal ? "rehearsal-messages.json" : "message-history.json")
        if let file, let data = try? Data(contentsOf: file) {
            receipts = (try? JSONDecoder().decode([MessageReceipt].self, from: data)) ?? []
        }
    }

    func record(_ status: MessageReceipt.Status, guest: UUID, ticket:UUID? = nil) {
        receipts.insert(MessageReceipt(guest:guest, ticket:ticket, date:.now, status:status), at:0)
        if receipts.count > 500 { receipts.removeLast(receipts.count - 500) }
        save()
    }

    func keep(_ guests: Set<UUID>) {
        let count = receipts.count
        receipts.removeAll { !guests.contains($0.guest) }
        if receipts.count != count { save() }
    }

    private func save() {
        guard let file else { return }
        do {
            try FileManager.default.createDirectory(at:file.deletingLastPathComponent(), withIntermediateDirectories:true)
            try JSONEncoder().encode(receipts).write(to:file, options:[.atomic, .completeFileProtection])
            var url = file
            var attributes = URLResourceValues()
            attributes.isExcludedFromBackup = true
            try url.setResourceValues(attributes)
            saveFailed = false
        } catch { saveFailed = true }
    }
}
