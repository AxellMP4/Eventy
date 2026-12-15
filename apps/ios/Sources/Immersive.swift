import SwiftUI
import ActivityKit

@MainActor enum DoorLive {
    typealias Counter = ActivityKit.Activity<DoorAttributes>

    static func content(for desk:Desk,event:Event) -> ActivityContent<DoorAttributes.ContentState> {
        let guests = desk.data.guests.filter { $0.eventId == event.id && $0.status == .accepted }
        let count = guests.filter { $0.usedAt != nil }.reduce(0) { $0+$1.arrived }
        let total = guests.reduce(0) { $0+$1.seats }
        let time = desk.synced ?? Date.now
        return ActivityContent(state:.init(entered:count,expected:total,updated:time),staleDate:min(time.addingTimeInterval(60),event.endsAt))
    }

    static func update(_ desk:Desk) {
        guard !desk.demo else { return }
        for item in Counter.activities {
            guard let event = desk.data.events.first(where: { $0.id == item.attributes.eventID && $0.canScan }) else {
                Task { await item.end(nil,dismissalPolicy:.immediate) }
                continue
            }
            let next = content(for:desk,event:event)
            let previous = item.content.state
            guard next.state.entered != previous.entered || next.state.expected != previous.expected ||
                    next.state.updated.timeIntervalSince(previous.updated) > 30 else { continue }
            Task { await item.update(next) }
        }
    }

    static func stop() async {
        for item in Counter.activities { await item.end(nil,dismissalPolicy:.immediate) }
    }
}

struct LiveDoorButton: View {
    @Environment(Desk.self) private var desk
    let event:Event
    @State private var running = false
    @State private var error = false
    @State private var working = false

    var body: some View {
        VStack(alignment:.leading,spacing:4) {
            Button(running ? "Arrêter le suivi des entrées" : "Suivre sur l’écran verrouillé",systemImage:"livephoto") {
                working = true
                Task {
                    defer { working = false }
                    let shouldStart = !running
                    await DoorLive.stop()
                    running = false
                    if shouldStart, !desk.stale, event.canScan, desk.event?.id == event.id {
                        do {
                            _ = try DoorLive.Counter.request(attributes:DoorAttributes(eventID:event.id),content:DoorLive.content(for:desk,event:event),pushType:nil)
                            running = true
                        } catch { self.error = true }
                    }
                }
            }.disabled(working || (desk.stale && !running)).frame(minHeight:44)
            Text("Compteur et jauge sans noms, également dans la Dynamic Island. Actualisation quand Eventy est ouvert.")
                .font(.caption).foregroundStyle(.secondary)
        }.onAppear { running = DoorLive.Counter.activities.contains { $0.attributes.eventID == event.id } }
        .alert("Activité en direct indisponible",isPresented:$error) { Button("OK") {} }
        message: { Text("Vérifiez les activités en direct dans les réglages d’Eventy.") }
    }
}

struct AmbientCover: View {
    @AppStorage("ambiance") private var ambiance = Ambiance.automatic
    let event:Event
    @Environment(\.accessibilityReduceTransparency) private var opaque
    var body: some View {
        ZStack {
            Color.ink
            if !opaque && ambiance != .black && ambiance != .obsidian {
                Landscape(event:event,live:false)
                    .scaleEffect(1.3).blur(radius:52,opaque:true)
                    .opacity(0.48)
                DayLight(event:event)
                ambiance.color(event).opacity(ambiance == .automatic ? 0 : 0.18)
                LinearGradient(colors:[.black.opacity(0.8),.black.opacity(0.36),.black.opacity(0.67),.black],
                               startPoint:.top,endPoint:.bottom)
            }
        }.saturation(ambiance == .mono ? 0 : 1).clipped().allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct DoorGlow: View {
    let success:Bool
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var burst = false
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius:26).strokeBorder((success ? Color.mint : Color.orange).opacity(0.6),lineWidth:1.6)
            if success && !reduced {
                ForEach(0..<18,id:\.self) { i in
                    Capsule().fill(i%2==0 ? Color.mint : Color.ice)
                        .frame(width:3,height:8)
                        .offset(y:burst ? -123 : -32)
                        .rotationEffect(.degrees(Double(i)*20))
                        .opacity(burst ? 0 : 1)
                }
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
        .onAppear { withAnimation(.easeOut(duration:0.75)) { burst = true } }
    }
}
