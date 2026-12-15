import SwiftUI
import ActivityKit

@MainActor enum DoorLive {
    typealias Counter = ActivityKit.Activity<DoorAttributes>

    static func content(for desk:Desk,event:Event) -> ActivityContent<DoorAttributes.ContentState> {
        let guests = desk.data.guests.filter { $0.eventId == event.id && $0.status == .accepted }
        let count = guests.filter { $0.usedAt != nil }.reduce(0) { $0+$1.seats }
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
    let event:Event
    var body: some View {
        GeometryReader { geo in
            Landscape(event:event,live:false)
                .frame(width:geo.size.width,height:geo.size.height*0.68)
                .scaleEffect(1.35).blur(radius:42).opacity(0.75)
                .overlay(event.ticketAccent.opacity(0.09))
                .mask(LinearGradient(colors:[.white,.white,.clear],startPoint:.top,endPoint:.bottom))
        }.clipped().allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct EventDock: View {
    @Environment(Desk.self) private var desk
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.dynamicTypeSize) private var type
    @Namespace private var dock
    private let tabs = [("Accueil","house.fill"),("Événements","calendar"),("Invités","person.2.fill"),("Scanner","qrcode.viewfinder"),("Activité","clock.fill")]
    var body: some View {
        HStack(spacing:0) {
            ForEach(tabs.indices,id:\.self) { i in
                let selected = desk.tab == i
                let count = i == 2 ? desk.count(.pending) : 0
                Button { desk.tab = i } label: {
                    VStack(spacing:4) {
                        Image(systemName:tabs[i].1).font(.system(size:19,weight:.semibold))
                            .overlay(alignment:.topTrailing) {
                                if count > 0 {
                                    Text(count>99 ? "99+" : String(count)).font(.system(size:10,weight:.bold))
                                        .foregroundStyle(.white).padding(3).background(.red,in:Capsule()).offset(x:13,y:-7)
                                }
                            }
                        if !type.isAccessibilitySize {
                            Text(tabs[i].0).font(.system(size:10,weight:.semibold)).lineLimit(1).minimumScaleFactor(0.7)
                        }
                    }.frame(maxWidth:.infinity,minHeight:52)
                     .foregroundStyle(selected ? Color.black : Color.white)
                     .background {
                        if selected { Capsule().fill(Color.ice).matchedGeometryEffect(id:"focus",in:dock) }
                     }
                }.buttonStyle(.plain)
                 .accessibilityLabel(tabs[i].0)
                 .accessibilityValue(count>0 ? "\(count) demandes" : "")
                 .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }.padding(5).background(.ultraThinMaterial,in:Capsule())
         .overlay(Capsule().strokeBorder(.white.opacity(0.15)))
         .animation(reduced ? nil : .spring(duration:0.34,bounce:0.23),value:desk.tab)
         .padding(.horizontal,12).padding(.bottom,5)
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
