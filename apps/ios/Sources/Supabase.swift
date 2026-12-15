import Foundation
import Security

private enum Vault {
    static func query(_ id: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "Eventy.v1",
         kSecAttrAccount as String: id]
    }
    static func read(_ id: String) -> String? {
        var q = query(id)
        q[kSecReturnData as String] = true
        var item: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }
    static func store(_ value: String, _ id: String) throws {
        let q = query(id)
        let fields = [kSecValueData as String: Data(value.utf8) as Any,
                      kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly as Any]
        var status = SecItemUpdate(q as CFDictionary, fields as CFDictionary)
        if status == errSecItemNotFound {
            status = SecItemAdd(q.merging(fields) { _, rhs in rhs } as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw Failure("Écriture dans le trousseau impossible. Actualisez la fiche avant de renouveler le billet.") }
    }
    static func erase(_ id: String) { SecItemDelete(query(id) as CFDictionary) }
}

@MainActor final class Supabase: Repository {
    // When deploying to another project, change both the portal and backend URLs.
    static let portalURL = "https://eventy-axellmp4.netlify.app"
    // Clé client publiable, sans privilège serveur. Les droits dépendent du JWT et de la base.
    private let base = URL(string: "https://zcydcwctaaixfehluqxr.supabase.co")!
    private let key = "sb_publishable_rUr_ao0pq7PbHX6nZJpHLw_Ve3WGR9F"
    private let http = URLSession(configuration: .ephemeral)
    private var access = ""
    private var deadline = Date.distantPast
    private var revoked = false
    private var refreshing: Task<Void, Error>?
    private struct Auth: Decodable { let accessToken, refreshToken: String; let expiresIn: Int }
    private struct Grant: Decodable { let ticketId: UUID?; let token: String? }
    static var canResume: Bool { Vault.read("session") != nil }
    private let json: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        decoder.dateDecodingStrategy = .custom { decoder in
            let raw = try decoder.singleValueContainer().decode(String.self)
            let format = ISO8601DateFormatter()
            format.formatOptions = [.withInternetDateTime,.withFractionalSeconds]
            if let date = format.date(from:raw) { return date }
            format.formatOptions = [.withInternetDateTime]
            if let date = format.date(from:raw) { return date }
            throw Failure("Date illisible.")
        }
        return decoder
    }()

    private func post(_ path: String, body: [String:Any], bearer: String? = nil) async throws -> Data {
        guard let url = URL(string:path,relativeTo:base) else { throw URLError(.badURL) }
        var request = URLRequest(url:url,timeoutInterval:15)
        request.httpMethod = "POST"
        request.setValue(key, forHTTPHeaderField:"apikey")
        request.setValue("application/json",forHTTPHeaderField:"Content-Type")
        if let bearer { request.setValue("Bearer "+bearer,forHTTPHeaderField:"Authorization") }
        request.httpBody = try JSONSerialization.data(withJSONObject:body)
        let (data,response) = try await http.data(for:request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status == 401 && bearer != nil { throw SessionExpired() }
        guard (200...299).contains(status) else {
            if path.contains("refresh_token") && (status == 400 || status == 401) { throw SessionExpired() }
            if path.contains("auth/") { throw Failure("Connexion refusée. Vérifiez votre adresse et votre mot de passe.") }
            let error = (try? JSONSerialization.jsonObject(with:data)) as? [String:Any]
            if error?["code"] as? String == "23505" { throw Failure("Ce numéro est déjà inscrit à cet événement.") }
            let messages = ["full":"Capacité atteinte.", "invalid_transition":"Le statut a changé. Actualisez la fiche.",
                            "forbidden":"Accès réservé à l’organisateur désigné.", "event_closed":"Événement fermé au contrôle."]
            throw Failure(messages[error?["message"] as? String ?? ""] ?? "Opération refusée. Actualisez les données.")
        }
        return data
    }

    private func authenticate(_ grant: String,_ fields: [String:String]) async throws {
        let data = try await post("/auth/v1/token?grant_type="+grant,body:fields)
        let session = try json.decode(Auth.self,from:data)
        guard !revoked else { throw SessionExpired() }
        try Vault.store(session.refreshToken,"session")
        access = session.accessToken
        deadline = .now.addingTimeInterval(Double(session.expiresIn)-60)
    }
    func login(_ email: String, _ password: String) async throws {
        try await authenticate("password",["email":email,"password":password])
    }
    func logout() {
        revoked = true
        Vault.erase("session")
        let current = access
        access = ""
        if !current.isEmpty {
            Task { _ = try? await post("/auth/v1/logout?scope=local",body:[:],bearer:current) }
        }
    }
    private func rpc(_ name: String,_ body: [String:Any]) async throws -> Data {
        guard !revoked else { throw SessionExpired() }
        if deadline <= .now {
            if let task = refreshing { try await task.value }
            else {
                guard let token = Vault.read("session") else { throw SessionExpired() }
                let task = Task { try await authenticate("refresh_token",["refresh_token":token]) }
                refreshing = task
                defer { refreshing = nil }
                try await task.value
            }
        }
        let data = try await post("/rest/v1/rpc/"+name,body:body,bearer:access)
        guard !revoked else { throw SessionExpired() }
        return data
    }
    func load() async throws -> Snapshot {
        try json.decode(Snapshot.self,from:await rpc("eventy_snapshot",[:]))
    }
    func save(_ event: Event, new: Bool) async throws -> UUID {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        encoder.dateEncodingStrategy = .iso8601
        var payload = try JSONSerialization.jsonObject(with:encoder.encode(event)) as? [String:Any] ?? [:]
        if new { payload.removeValue(forKey:"id") }
        return try json.decode(UUID.self,from:await rpc("save_event",["p_event":payload]))
    }
    func save(_ guest: Guest, new: Bool) async throws {
        var args: [String:Any] = ["p_event":guest.eventId.uuidString,"p_guest":NSNull(),
            "p_first":guest.firstName,"p_last":guest.lastName,"p_phone":guest.phone]
        if !new { args["p_guest"] = guest.id.uuidString }
        _ = try await rpc("save_guest",args)
    }
    func remove(event: UUID, guest: UUID?) async throws {
        if let guest { _ = try await rpc("remove_guest",["p_event":event.uuidString,"p_guest":guest.uuidString]) }
        else { _ = try await rpc("remove_event",["p_event":event.uuidString]) }
    }
    func decide(_ guest: Guest, decision: String) async throws {
        let data = try await rpc("decide",["p_guest":guest.id.uuidString,"p_decision":decision])
        let grant = try json.decode(Grant.self,from:data)
        if let old = guest.ticketId { Vault.erase(old.uuidString) }
        if let id = grant.ticketId, let token = grant.token { try Vault.store(token,id.uuidString) }
    }
    func check(_ token: String,event: UUID) async throws -> Entry {
        try json.decode(Entry.self,from:await rpc("check_entry",["p_event":event.uuidString,"p_token":token]))
    }
    func token(for guest: Guest) -> String? { guest.ticketId.flatMap { Vault.read($0.uuidString) } }
}

struct SessionExpired: Error {}
