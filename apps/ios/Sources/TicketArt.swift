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

    var perforated: Bool { ticketTheme.layout == "foil" }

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
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.scenePhase) private var phase
    @State private var visible = false
    @State private var tilt = CGSize.zero
    @GestureState private var drag: CGSize?
    private var active: Bool { visible && !mini && !reduced && phase == .active && event.ticketTilt > 0 }
    private var theme: TicketTheme { event.ticketTheme }
    private var displacement: CGSize {
        guard active else { return .zero }
        let v = drag ?? tilt
        let scale = CGFloat(event.ticketTilt)/2
        return CGSize(width:v.width*scale,height:v.height*scale)
    }

    var body: some View {
        let d = displacement
        let strength = Double(d.width)
        ZStack(alignment:.bottomLeading) {
            Landscape(event:event.ticketScene,live:!mini)
                .scaleEffect(1.09).offset(x:-d.width*7,y:-d.height*5)
            Color(ticketRGB:theme.base).opacity(theme.paper ? 0.06 : 0.24)
            Color.clear.overlay { decoration.offset(x:d.width*7,y:d.height*4) }
            if event.ticketFoil && !mini {
                PrismaticInk(d:d)
            }
            if event.ticketFoil {
                LinearGradient(colors:[.clear,.cyan.opacity(0.14),.white.opacity(0.38),.pink.opacity(0.16),.clear],
                               startPoint:.topLeading,endPoint:.bottomTrailing)
                    .frame(width:mini ? 54 : 124)
                    .rotationEffect(.degrees(18)).scaleEffect(y:2)
                    .offset(x:mini ? 50 : 154+d.width*148+d.height*50)
                    .blendMode(.screen)
            }
            LinearGradient(colors:[.clear,.black.opacity(0.75)],startPoint:.top,endPoint:.bottom)
            VStack(alignment:theme.layout == "frame" ? .center : .leading,spacing:mini ? 6 : 12) {
                HStack {
                    Text(!mini && event.ticketFoil ? "EVENTY" : "🦅  EVENTY").tracking(mini ? 1 : 2).minimumScaleFactor(0.7)
                    Spacer()
                    if !mini && event.ticketFoil {
                        EagleSeal(angle:d.width*115+d.height*55)
                    } else { Text(theme.mark).font(mini ? .caption : .title2) }
                }.font(mini ? .caption2.bold() : .caption.bold())
                Spacer(minLength:mini ? 6 : 22)
                let title = mini ? theme.name : (event.name.isEmpty ? "Votre événement" : event.name)
                Text((theme.layout == "stage" || event.perforated) && !mini ? title.uppercased() : title)
                    .font(.system(mini ? .callout : event.perforated ? .title2 : .largeTitle,design:theme.font,weight:theme.layout == "stage" || event.perforated ? .black : .semibold))
                    .italic(theme.layout == "paper")
                    .multilineTextAlignment(theme.layout == "frame" ? .center : .leading)
                    .fixedSize(horizontal:false,vertical:true)
            }.foregroundStyle(.white).shadow(radius:4).padding(mini ? 10 : 20)
             .offset(x:d.width*3,y:d.height*2)
        }
        .frame(minHeight:mini ? 94 : 150)
        .clipped()
        .contentShape(Rectangle())
        .rotation3DEffect(.degrees(-Double(d.height)*5),axis:(1,0,0),perspective:0.6)
        .rotation3DEffect(.degrees(strength*5),axis:(0,1,0),perspective:0.6)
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

    @ViewBuilder private var decoration: some View {
        let accent = event.ticketAccent
        switch theme.layout {
        case "foil":
            ZStack {
                ForEach(0..<9,id:\.self) { i in
                    Ellipse().stroke(.white.opacity(0.17),lineWidth:0.6)
                        .rotationEffect(.degrees(Double(i)*7-27))
                        .frame(width:mini ? 82 : 240,height:mini ? 44 : 104)
                }
            }.frame(maxWidth:.infinity,alignment:.trailing).offset(x:30)
        case "frame":
            Rectangle().strokeBorder(accent,lineWidth:1).padding(7)
            Rectangle().strokeBorder(accent.opacity(0.5),lineWidth:1).padding(11)
        case "stage", "prism":
            HStack(spacing:theme.layout == "stage" ? 5 : 15) {
                ForEach(0..<5,id:\.self) { i in
                    Rectangle().fill(theme.layout == "stage" ? accent : [Color.pink,.cyan,.white,.yellow,.purple][i])
                        .frame(width:theme.layout == "stage" ? 5 : 24)
                }
            }.opacity(theme.layout == "stage" ? 0.65 : 0.25)
             .rotationEffect(.degrees(28)).scaleEffect(y:2)
             .frame(maxWidth:.infinity,alignment:.trailing).padding(.trailing,24)
        case "rail":
            VStack { Spacer(); HStack(spacing:4) {
                ForEach(0..<44,id:\.self) { _ in Rectangle().fill(Color(ticketRGB:theme.base)).frame(height:6) }
            }}
        default:
            ZStack {
                ForEach(0..<4,id:\.self) { i in
                    Circle().strokeBorder(.white.opacity(0.38),lineWidth:0.7)
                        .padding(CGFloat(i)*6)
                        .offset(x:theme.paper ? CGFloat(i)*11 : 0)
                }
            }.frame(width:mini ? 80 : 164,height:mini ? 80 : 164)
             .frame(maxWidth:.infinity,alignment:.trailing).offset(x:18,y:-10)
        }
    }

    @MainActor private func followPhone() async {
        let manager = CMMotionManager()
        guard manager.isDeviceMotionAvailable else { return }
        manager.deviceMotionUpdateInterval = 1.0/60
        manager.startDeviceMotionUpdates()
        defer { manager.stopDeviceMotionUpdates() }
        var zero: CMAcceleration?
        while !Task.isCancelled {
            do { try await Task.sleep(for:.milliseconds(16)) } catch { break }
            guard let g = manager.deviceMotion?.gravity else { continue }
            guard let origin = zero else { zero = g; continue }
            let x = max(-1,min(1,(g.x-origin.x)*2.8))
            let y = max(-1,min(1,(g.y*origin.z-g.z*origin.y)*2.8))
            let next = CGSize(width:tilt.width*0.87+x*0.13,height:tilt.height*0.87+y*0.13)
            if abs(next.width-tilt.width)+abs(next.height-tilt.height)>0.003 { tilt = next }
        }
    }
}
