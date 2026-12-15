import SwiftUI

@MainActor @Observable final class Desk {
    let source: any Repository
    let demo: Bool
    let messages: MessageHistory
    var data = Snapshot()
    var activeID: UUID?
    var tab = 0
    var evening = false
    var filter: Status?
    var scansOnly = false
    var message: String?
    var stale = false
    var expired = false
    var busy = false
    var synced: Date?
    var live = false
    var incoming: UUID?
    private(set) var completedChanges = 0
    private var revision = 0
    @ObservationIgnored private var scheduledRefresh: Task<Void,Never>?
    @ObservationIgnored private var refreshing = false
    @ObservationIgnored private var refreshAgain = false

    // One trailing read per burst even when both the scanner and Realtime report it.
    func scheduleRefresh() {
        guard scheduledRefresh == nil, !expired else { return }
        scheduledRefresh = Task { [weak self] in
            do { try await Task.sleep(for:.milliseconds(320)) } catch { return }
            self?.scheduledRefresh = nil
            await self?.refresh()
        }
    }

    init(_ repo: any Repository, demo: Bool = false) {
        source = repo
        self.demo = demo
        messages = MessageHistory(localOnly:demo)
    }
    var event: Event? { data.events.first { $0.id == activeID } }
    var people: [Guest] { data.guests.filter { $0.eventId == activeID } }
    var feed: [Activity] { data.activity.filter { $0.eventId == activeID } }
    func count(_ status: Status) -> Int { people.filter { $0.status == status }.count }
    func apply(_ snapshot: Snapshot) {
        if let version = snapshot.workspaceVersion, version == data.workspaceVersion {
            synced = .now
            stale = false
            DoorLive.update(self)
            return
        }
        if synced != nil && UserDefaults.standard.bool(forKey:"incomingAlerts") {
            let existing = Set(data.guests.map(\.id))
            if let guest = snapshot.guests.first(where: { $0.status == .pending && !existing.contains($0.id) }),
               snapshot.activity.contains(where:{ $0.targetId == guest.id && $0.action == "pending" }) {
                incoming = guest.eventId
            }
        }
        data = snapshot
        if !messages.receipts.isEmpty { messages.keep(Set(snapshot.guests.map(\.id))) }
        if event == nil {
            activeID = (snapshot.events.first { !$0.archived && $0.endsAt > .now } ?? snapshot.events.first)?.id
        }
        synced = .now
        stale = false
        DoorLive.update(self)
    }
    func refresh() async {
        guard !expired, !Task.isCancelled else {return}
        if refreshing || busy {refreshAgain=true;return}
        scheduledRefresh?.cancel()
        scheduledRefresh=nil
        refreshing=true
        defer {
            refreshing=false
            if refreshAgain && !busy {refreshAgain=false;scheduleRefresh()}
        }
        revision += 1
        let request = revision
        do {
            let update = try await source.load()
            if request == revision && !Task.isCancelled { apply(update) }
        } catch is SessionExpired { expired = true }
        catch { if request == revision && !Task.isCancelled { stale = true } }
    }
    @discardableResult
    func change(_ operation: () async throws -> Void) async -> Bool {
        guard !busy else { return false }
        busy = true
        revision += 1
        defer {
            busy = false
            if refreshAgain && !refreshing {refreshAgain=false;scheduleRefresh()}
        }
        do {
            try await operation()
            completedChanges += 1
            do { apply(try await source.load()) }
            catch is SessionExpired { expired = true }
            catch { stale = true; message = "Modification enregistrée. Actualisation impossible." }
            return true
        } catch is SessionExpired { expired = true }
        catch {
            if error is URLError { stale = true }
            message = (error as? Failure)?.message ?? "Réponse non reçue. Actualisez avant de réessayer."
        }
        return false
    }
    func select(_ id: UUID, tab target: Int = 0) {
        activeID = id
        filter = nil
        tab = target
    }
}
