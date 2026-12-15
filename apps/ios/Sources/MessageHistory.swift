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
    let date: Date
    let status: Status
}

@MainActor @Observable
final class MessageHistory {
    private let file: URL?
    private(set) var receipts: [MessageReceipt] = []
    private(set) var saveFailed = false

    init(localOnly: Bool) {
        file = localOnly ? nil : URL.applicationSupportDirectory.appending(path: "message-history.json")
        if let file, let data = try? Data(contentsOf: file) {
            receipts = (try? JSONDecoder().decode([MessageReceipt].self, from: data)) ?? []
        }
    }

    func record(_ status: MessageReceipt.Status, guest: UUID) {
        receipts.insert(MessageReceipt(guest:guest, date:.now, status:status), at:0)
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
            saveFailed = false
        } catch { saveFailed = true }
    }
}
