import Foundation
import Security

enum Vault {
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
    static let portalURL = EventyPortal.netlify
    // Clé client publiable, sans privilège serveur. Les droits dépendent du JWT et de la base.
    private let base = URL(string: "https://zcydcwctaaixfehluqxr.supabase.co")!
    private let key = "sb_publishable_rUr_ao0pq7PbHX6nZJpHLw_Ve3WGR9F"
    private let http = URLSession(configuration: .ephemeral)
    private var access = ""
    private var deadline = Date.distantPast
    private var revoked = false
    private var refreshing: Task<Void, Error>?
    private struct Auth: Decodable {
        struct Account:Decodable {let id:UUID}
        let user:Account?
        let accessToken, refreshToken: String
        let expiresIn: Int
    }
    private(set) var addressBook:String?
    private struct Grant: Decodable { let ticketId: UUID?; let token: String? }
    static var canResume: Bool { Vault.read("session") != nil }
    private let json = Supabase.makeDecoder()

    nonisolated private static func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let precise = Date.ISO8601FormatStyle(includingFractionalSeconds:true)
        let plain = Date.ISO8601FormatStyle()
        decoder.dateDecodingStrategy = .custom { decoder in
            let raw = try decoder.singleValueContainer().decode(String.self)
            if let date = try? precise.parse(raw) { return date }
            if let date = try? plain.parse(raw) { return date }
            throw Failure("Date illisible.")
        }
        return decoder
    }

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
            let messages = ["not_due":"Les 30 jours ne sont pas écoulés.", "list_changed":"La liste a changé. Actualisez avant de confirmer.", "full":"Capacité atteinte.", "invalid_transition":"Le statut a changé. Actualisez la fiche.",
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
        addressBook=session.user.map{"directory."+$0.id.uuidString}
        access = session.accessToken
        deadline = .now.addingTimeInterval(Double(session.expiresIn)-60)
    }
    func createTeamAccount(_ email:String,_ password:String) async throws {
        _ = try await post("/auth/v1/signup",body:["email":email,"password":password])
    }
    func login(_ email: String, _ password: String) async throws {
        try await authenticate("password",["email":email,"password":password])
    }
    func logout() {
        revoked = true
        addressBook=nil
        Vault.erase("session")
        let current = access
        access = ""
        if !current.isEmpty {
            Task { _ = try? await post("/auth/v1/logout?scope=local",body:[:],bearer:current) }
        }
    }
    func rpc(_ name: String,_ body: [String:Any]) async throws -> Data {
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
    private struct Changes: Decodable, Sendable {
        let version: String
        let snapshot: Snapshot?
    }
    private var cache: Changes?
    private var readID = 0

    func load() async throws -> Snapshot {
        readID += 1
        let request = readID
        let previous = cache
        let data:Data
        do { data = try await rpc("workspace",["p_version": previous?.version ?? ""]) }
        catch is Failure where previous?.snapshot?.events.first?.delegation != nil {
            cache=nil;throw SessionExpired()
        }
        try Task.checkCancellation()
        // A complete workspace may contain thousands of guests and encoded covers.
        let update = try await Task.detached(priority:.userInitiated) {
            try Supabase.makeDecoder().decode(Changes.self,from:data)
        }.value
        try Task.checkCancellation()
        guard !revoked else {throw SessionExpired()}
        if var snapshot = update.snapshot {
            snapshot.workspaceVersion = update.version
            if request == readID { cache = Changes(version:update.version,snapshot:snapshot) }
            return snapshot
        }
        guard previous?.version == update.version, let snapshot = previous?.snapshot else {
            throw Failure("Données indisponibles. Actualisez.")
        }
        return snapshot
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
        args["p_badge"] = guest.badge
        args["p_tint"] = guest.tint
        args["p_shimmer"] = guest.shimmer
        _ = try await rpc("save_profile",args)
    }
    func clearExpired(_ event:UUID, count:Int) async throws {
        _ = try await rpc("clear_expired_guests",["p_event":event.uuidString,"p_count":count])
        eraseTickets(event:event,guest:nil)
    }
    private func eraseTickets(event:UUID,guest:UUID?) {
        for g in cache?.snapshot?.guests ?? [] where g.eventId == event && (guest == nil || g.id == guest) {
            if let id = g.ticketId { Vault.erase(id.uuidString) }
            for ticket in g.previousTickets ?? [] { Vault.erase(ticket.id.uuidString) }
        }
    }
    func remove(event: UUID, guest: UUID?) async throws {
        if let guest { _ = try await rpc("remove_guest",["p_event":event.uuidString,"p_guest":guest.uuidString]) }
        else { _ = try await rpc("remove_event",["p_event":event.uuidString]) }
        eraseTickets(event:event,guest:guest)
    }
    func handoff(_ event:UUID,_ request:UUID,accept:Bool,old:UUID?) async throws {
        let data=try await rpc("echo_manage",["p_event":event.uuidString,"p_action":accept ? "accept":"reject","p_id":request.uuidString])
        if accept {
            let result=try json.decode(Grant.self,from:data)
            if let id=result.ticketId,let token=result.token {
                try Vault.store(token,id.uuidString)
                if let old {Vault.erase(old.uuidString)}
            }
        }
    }
    func detach(_ g:Guest, first:String,last:String,phone:String) async throws {
        let data=try await rpc("eclipse_split",["p_event":g.eventId.uuidString,"p_guest":g.id.uuidString,
            "p_first":first.clean,"p_last":last.clean,"p_phone":phone.normalizedPhone,"p_expected":g.companions])
        let grant=try json.decode(Grant.self,from:data)
        if let id=grant.ticketId,let token=grant.token {try Vault.store(token,id.uuidString)}
    }
    func eclipse(_ event:UUID,_ data:[String:Any]) async throws -> [EclipseEntry] {
        try json.decode([EclipseEntry].self,from:await rpc("eclipse_manage",["p_event":event.uuidString,"p_data":data]))
    }
    func decide(_ guest: Guest, decision: String) async throws {
        let data = try await rpc("decide",["p_guest":guest.id.uuidString,"p_decision":decision])
        let grant = try json.decode(Grant.self,from:data)
        if let old = guest.ticketId { Vault.erase(old.uuidString) }
        if let id = grant.ticketId, let token = grant.token { try Vault.store(token,id.uuidString) }
    }
    func pulse<T:Decodable>(_ event:UUID,_ data:[String:Any]) async throws -> T {
        try json.decode(T.self,from:await rpc("pulse",["p_event":event.uuidString,"p_data":data]))
    }
    func gate(_ token:String,event:UUID,door:String,leaving:Bool,count:Int,request:UUID) async throws -> Entry {
        try json.decode(Entry.self,from:await rpc("pulse_gate",["p_count":count,"p_request":request.uuidString,"p_event":event.uuidString,"p_token":token,"p_door":door,"p_exit":leaving]))
    }
    func check(_ token: String,event: UUID) async throws -> Entry {
        try json.decode(Entry.self,from:await rpc("check_entry",["p_event":event.uuidString,"p_token":token]))
    }
    func token(for guest: Guest) -> String? { guest.ticketId.flatMap { Vault.read($0.uuidString) } }
}

struct SessionExpired: Error {}

// Les messages ne sont que des signaux. Les données affichées viennent toujours
// de la lecture organisateur, après vérification de la session et des droits.
extension Supabase {
    func listen(_ desk: Desk) async {
        while !Task.isCancelled && !revoked && !desk.expired {
            if !access.isEmpty && deadline > .now {
                do { try await watchActivity(desk) } catch { }
            }
            desk.live = false
            do { try await Task.sleep(for:.seconds(5)) } catch { return }
        }
    }

    private func watchActivity(_ desk: Desk) async throws {
        guard var url = URLComponents(url:base,resolvingAgainstBaseURL:false) else { return }
        url.scheme = "wss"
        url.path = "/realtime/v1/websocket"
        url.queryItems = [URLQueryItem(name:"apikey", value:key),URLQueryItem(name:"vsn",value:"1.0.0")]
        guard let endpoint = url.url else { return }
        let socket = http.webSocketTask(with:endpoint)
        let topic = "realtime:eventy-activity"
        let join: [String:Any] = ["topic":topic,"event":"phx_join","ref":"1",
            "payload":["access_token":access,"config":["postgres_changes":[
                ["event":"INSERT","schema":"public","table":"activity"]
            ]]]]
        let payload = try JSONSerialization.data(withJSONObject:join)
        let expiry = deadline
        socket.resume()
        defer { socket.cancel(with:.goingAway,reason:nil) }
        try await socket.send(.string(String(decoding:payload,as:UTF8.self)))
        let heartbeat = Task {
            var sequence = 1
            while !Task.isCancelled {
                do { try await Task.sleep(for:.seconds(20)) } catch { return }
                if Date.now >= expiry { socket.cancel(with:.goingAway,reason:nil); return }
                sequence += 1
                do {
                    try await socket.send(.string(#"{"topic":"phoenix","event":"heartbeat","payload":{},"ref":"\#(sequence)"}"#))
                } catch { socket.cancel(with:.goingAway,reason:nil); return }
            }
        }
        defer { heartbeat.cancel() }
        try await withTaskCancellationHandler {
            while !Task.isCancelled && !revoked {
                let frame = try await socket.receive()
                let data: Data
                switch frame {
                case .string(let value): data = Data(value.utf8)
                case .data(let value): data = value
                @unknown default: continue
                }
                guard let info = try JSONSerialization.jsonObject(with:data) as? [String:Any],
                      info["topic"] as? String == topic else { continue }
                let message = info["event"] as? String
                let body = info["payload"] as? [String:Any]
                if message == "phx_error" || message == "phx_close" || body?["status"] as? String == "error" { return }
                if message == "system" && body?["status"] as? String == "ok" {
                    desk.live = true
                    await desk.refresh()
                }
                if message == "postgres_changes" {
                    desk.live = true
                    desk.scheduleRefresh()
                }
            }
        } onCancel: { socket.cancel(with:.goingAway,reason:nil) }
    }
}
