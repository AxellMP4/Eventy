import SwiftUI
import CoreMotion

struct TicketTheme: Decodable, Sendable {
    let name, layout, base, accent, mark: String
    var scene: Int? = nil
    var paper: Bool { layout == "paper" || layout == "rail" }
    var ink: Color { paper ? Color(ticketRGB:"201e27") : .white }
    var font: Font.Design {
        switch layout {
        case "rail": .monospaced
        case "stage", "prism", "foil": .rounded
        default: .serif
        }
    }
}

struct TicketCatalog: Decodable, Sendable {
    struct Ink: Decodable, Sendable {
        let name, light, dark: String
    }
    let styles: [TicketTheme]
    let inks: [Ink]
    static let shared: Self = {
        if let url = Bundle.main.url(forResource:"TicketThemes",withExtension:"json"),
           let data = try? Data(contentsOf:url),
           let catalog = try? JSONDecoder().decode(Self.self,from:data), !catalog.styles.isEmpty {
            return catalog
        }
        return Self(styles:[TicketTheme(name:"Clair de lune",layout:"orbit",base:"0e1b35",accent:"acdcff",mark:"☾")],inks:[])
    }()
}

extension Color {
    init(ticketRGB hex: String) {
        let c = Int(hex,radix:16) ?? 0xffffff
        self.init(red:Double(c >> 16)/255,green:Double((c >> 8) & 255)/255,blue:Double(c & 255)/255)
    }
}

extension Event {
    var ticketTheme: TicketTheme {
        let styles = TicketCatalog.shared.styles
        return styles[styles.indices.contains(ticketStyle) ? ticketStyle : 0]
    }

    mutating func chooseTheme(_ i: Int) {
        let suggested = ticketTheme.scene
        ticketStyle = i
        if let art = ticketTheme.scene {
            ticketArt = art
        } else if suggested == ticketArt {
            ticketArt = -2
        }
    }

    var ticketAccent: Color {
        let inks = TicketCatalog.shared.inks
        guard inks.indices.contains(ticketTint-1) else { return Color(ticketRGB:ticketTheme.accent) }
        let ink = inks[ticketTint-1]
        return Color(ticketRGB:ticketTheme.paper ? ink.dark : ink.light)
    }

    var ticketScene: Event {
        var scene = self
        if ticketArt != -2 {
            scene.art = ticketArt
            scene.cover = ""
            scene.hue = 0
        }
        scene.published = true
        return scene
    }

    var ticketDates: String {
        var calendar = Calendar(identifier:.gregorian)
        calendar.timeZone = TimeZone(identifier:"Europe/Paris") ?? .current
        let full = Date.FormatStyle(date:.abbreviated,time:.shortened,locale:Locale(identifier:"fr_FR"),timeZone:calendar.timeZone)
        let short = Date.FormatStyle(date:.omitted,time:.shortened,locale:Locale(identifier:"fr_FR"),timeZone:calendar.timeZone)
        let same = calendar.isDate(startsAt,inSameDayAs:endsAt)
        return startsAt.formatted(full) + " – " + endsAt.formatted(same ? short : full)
    }
}

// Le QR reste dans une vue sœur, hors des transformations et des mises à jour du capteur.
struct TicketArt: View {
    let event: Event
    var mini = false
    var stationary = false
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.scenePhase) private var phase
    @State private var visible = false
    @State private var tilt = CGSize.zero
    @GestureState private var drag: CGSize?
    @AppStorage("echoMotion") private var motion=1
    private var active: Bool { motion>0 && !EchoMotion.constrained && visible && !stationary && !mini && !reduced && phase == .active && event.ticketTilt > 0 }
    private var theme: TicketTheme { event.ticketTheme }
    private var alternate: Event {
        var scene = event.ticketScene
        scene.art = (max(0,scene.art)+37) % Scenery.names.count
        scene.cover = ""
        return scene
    }
    private var displacement: CGSize {
        guard active else { return .zero }
        let v = drag ?? tilt
        let scale = CGFloat(event.ticketTilt)/2
        return CGSize(width:v.width*scale,height:v.height*scale)
    }

    var body: some View {
        let d = displacement
        ZStack {
            Group { if event.usesStage {
                Image("LiveAudience").resizable().hueRotation(.degrees(Double(event.ticketScene.hue)))
                    .scaleEffect(1.035).offset(x:-d.width*4,y:-d.height*3)
            } else {
                Landscape(event:event.ticketScene,live:!mini)
                    .scaleEffect(1.05).offset(x:-d.width*4,y:-d.height*3)
            }
            }.id(event.ticketArt).transition(.opacity)
            if active && event.ticketFoil && abs(d.width) > 0.15 {
                Landscape(event:alternate,live:false)
                    .opacity(min(0.94,(abs(d.width)-0.15)*1.45))
                    .mask(LinearGradient(colors:[.white.opacity(0.55),.white],startPoint:.leading,endPoint:.trailing))
            }
            if !mini && !stationary {
                TimelineView(.periodic(from:.now,by:300)) { time in
                    let hour = Double(Calendar.current.component(.hour,from:time.date))
                    let daylight = (1 - cos(hour*Double.pi/12))/2
                    LinearGradient(colors:[Color.indigo.opacity(0.23*(1-daylight)),LensPalette.champagne.opacity(0.16*daylight),.clear],startPoint:.topTrailing,endPoint:.bottomLeading)
                }
            }
            LinearGradient(colors:[.black.opacity(event.usesStage ? 0.41 : 0.16),.clear],startPoint:.leading,endPoint:.trailing)
            LinearGradient(colors:[.clear,Color(ticketRGB:event.stubBase).opacity(0.90)],startPoint:UnitPoint(x:0.5,y:0.57),endPoint:.bottom)
            Skin(look:event.appearance,shift:d)
            if event.ticketFoil { PrismaticInk(d:d) }
            if mini {
                VStack(alignment:.leading,spacing:4) {
                    Text("EVENTY").tracking(1.6).font(.caption2.bold())
                    Spacer(minLength:12)
                    Text(theme.name).font(.system(.callout,design:theme.font,weight:.bold))
                }.foregroundStyle(.white).padding(10).frame(maxWidth:.infinity,alignment:.leading)
            }
        }
        .frame(minHeight:mini ? 94 : 0)
        .clipped()
        .overlay(alignment:.topTrailing) {
            if event.ticketFoil && !mini {
                GeometryReader { proxy in
                    let size = proxy.size.width * 0.135
                    EagleSeal(angle:d.width*115+d.height*55).phaseAnimator([0.0,1.0],trigger:active) { seal,p in seal.scaleEffect(active && motion==2 ? 1+p*0.08 : 1) } animation:{_ in .smooth(duration:0.55)}
                        .transition(.scale.combined(with:.opacity))
                        .frame(width:size,height:size)
                        .position(x:proxy.size.width*0.882,y:proxy.size.height*0.207)
                }.allowsHitTesting(false)
            }
        }
        .animation(reduced ? nil : .easeInOut(duration:0.28),value:event.ticketArt)
        .contentShape(Rectangle())
        .animation(reduced ? nil : .smooth(duration:0.18),value:drag)
        .simultaneousGesture(DragGesture(minimumDistance:6).updating($drag) { value,state,_ in
            state = CGSize(width:max(-1,min(1,value.translation.width/95)),height:max(-1,min(1,value.translation.height/95)))
        },including:active ? .all : .none)
        .onGeometryChange(for:Bool.self) { proxy in
            let frame = proxy.frame(in:.scrollView)
            let height = proxy.bounds(of:.scrollView)?.height ?? .infinity
            return frame.maxY > 0 && frame.minY < height
        } action: { visible = $0 }
        .task(id:active) {
            guard active else { tilt = .zero; return }
            await followPhone()
        }
    }

    @MainActor private func followPhone() async {
        let manager = CMMotionManager()
        guard manager.isDeviceMotionAvailable else { return }
        manager.deviceMotionUpdateInterval = motion==2 ? 1.0/60 : 1.0/30
        manager.startDeviceMotionUpdates()
        defer { manager.stopDeviceMotionUpdates() }
        var zero: CMAcceleration?
        while !Task.isCancelled {
            do { try await Task.sleep(for:.milliseconds(motion==2 ? 16 : 33)) } catch { break }
            guard let g = manager.deviceMotion?.gravity else { continue }
            guard let origin = zero else { zero = g; continue }
            let x = max(-1,min(1,(g.x-origin.x)*2.8))
            let y = max(-1,min(1,(g.y*origin.z-g.z*origin.y)*2.8))
            let next = CGSize(width:tilt.width*0.87+x*0.13,height:tilt.height*0.87+y*0.13)
            if abs(next.width-tilt.width)+abs(next.height-tilt.height)>0.003 { tilt = next }
        }
    }
}
