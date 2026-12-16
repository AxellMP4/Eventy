import SwiftUI

enum Layout {
    static let margin: CGFloat = 18
    static let gap: CGFloat = 14
    static let radius: CGFloat = 18
}

extension View {
    func panel(_ radius: CGFloat = Layout.radius) -> some View {
        background(Color.surface,in:RoundedRectangle(cornerRadius:radius,style:.continuous))
            .overlay {
                RoundedRectangle(cornerRadius:radius,style:.continuous)
                    .strokeBorder(.white.opacity(0.038),lineWidth:1).allowsHitTesting(false)
            }
    }
    func eventyPage(_ title: String) -> some View {
        background(Color.ink.ignoresSafeArea())
            .navigationTitle(title).navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.automatic,for:.navigationBar)
    }
}

struct SearchBar: View {
    @Binding var query: String
    let placeholder: String
    @FocusState private var active:Bool
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body: some View {
        HStack(spacing:10) {
            Button {active.toggle()} label:{Image(systemName:"magnifyingglass").foregroundStyle(active ? Color.ice:.secondary).scaleEffect(active ? 1.15:1).frame(height:44)}.accessibilityLabel("Rechercher")
            TextField(placeholder,text:$query).focused($active).autocorrectionDisabled().submitLabel(.search)
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName:"xmark.circle.fill").frame(width:38,height:44)
                }.accessibilityLabel("Effacer la recherche")
            }
        }.padding(.horizontal,16).frame(minHeight:48).liquid(active ? Color.ice.opacity(0.1):.clear)
            .padding(.horizontal,active ? 0:4).animation(reduced ? nil:.smooth(duration:0.22),value:active)
    }
}

// L’illustration garde son point focal quelle que soit la largeur de la carte.
struct Horizon: View {
    let daylight: Bool
    var progress:Double? = nil
    var body: some View {
        Canvas { context,size in
            let w = size.width, h = size.height
            let sky = daylight ?
                [Color(red:0.06,green:0.2,blue:0.28),Color(red:0.25,green:0.65,blue:0.65),Color(red:1,green:0.81,blue:0.60)] :
                [Color(red:0.02,green:0.06,blue:0.20),Color(red:0.09,green:0.32,blue:0.72),Color(red:0.62,green:0.78,blue:1)]
            context.fill(Path(CGRect(origin:.zero,size:size)),with:.linearGradient(Gradient(colors:sky),
                startPoint:.zero,endPoint:CGPoint(x:0,y:h*0.73)))
            let arc = progress ?? 0.5
            let center = CGPoint(x:w*(0.725+0.16*arc),y:h*(0.49-0.14*sin(arc * .pi)))
            let r = min(w*0.072,h*0.16)
            context.fill(Path(ellipseIn:CGRect(x:center.x-4*r,y:center.y-4*r,width:8*r,height:8*r)),
                with:.radialGradient(Gradient(colors:[.white.opacity(0.64),.clear]),center:center,startRadius:r,endRadius:4*r))
            context.fill(Path(ellipseIn:CGRect(x:center.x-r,y:center.y-r,width:2*r,height:2*r)),
                         with:.color(daylight ? Color(red:1,green:0.94,blue:0.79) : .white))
            if !daylight {
                for i in 1...35 {
                    let x = w * CGFloat((i*37)%103)/103
                    let y = h * CGFloat((i*i*13)%47)/100
                    let d: CGFloat = i.isMultiple(of:5) ? 2 : 1
                    context.fill(Path(ellipseIn:CGRect(x:x,y:y,width:d,height:d)),with:.color(.white.opacity(0.7)))
                }
            }
            let mountain = daylight ? Color(red:0.03,green:0.23,blue:0.26) : Color(red:0.04,green:0.13,blue:0.34)
            for i in 0..<3 {
                var ridge = Path()
                ridge.move(to:CGPoint(x:0,y:h))
                for j in 0...100 {
                    let x = Double(j)/100.0
                    let offset = (x - 0.8) * 7.0
                    let y: Double = 0.39 + 0.09*Double(i) + 0.22*exp(-offset * offset)
                        + sin(x*27+Double(i)*2)*0.045 + sin(x*52+Double(i))*0.016
                    ridge.addLine(to:CGPoint(x:w*CGFloat(x),y:h*CGFloat(y)))
                }
                ridge.addLine(to:CGPoint(x:w,y:h))
                ridge.closeSubpath()
                context.fill(ridge,with:.color(mountain.opacity(0.45+Double(i)*0.24)))
            }
            let lake = CGRect(x:0,y:h*0.72,width:w,height:h*0.28)
            context.fill(Path(lake),with:.linearGradient(Gradient(colors:[sky[1],mountain,.ink]),
                startPoint:CGPoint(x:0,y:lake.minY),endPoint:CGPoint(x:0,y:h)))
            for n in 0..<10 {
                let length = r * CGFloat((n*17)%11+4)/9
                let strip = CGRect(x:center.x-length/2+CGFloat(n%3)*3,y:lake.minY+CGFloat(n)*h*0.019,width:length,height:1)
                context.fill(Path(strip),with:.color(.white.opacity(0.68-Double(n)*0.065)))
            }
        }
        .accessibilityHidden(true).allowsHitTesting(false)
    }
}

struct EventHero: View {
    let event: Event
    var compact = false
    var preview = false
    var embedded = false
    var localSky = false
    var selected = true
    var homeHeight: CGFloat = 220
    @Environment(\.dynamicTypeSize) private var type
    var depth: CGFloat = 0
    var body: some View {
        VStack(alignment:.leading,spacing:9) {
            HStack(spacing:7) {
                Circle().fill(event.canScan ? Color.mint : Color.secondary).frame(width:7,height:7)
                Text(event.state.uppercased()).font(.caption2.weight(.bold)).tracking(1.3).layoutPriority(1)
                    .lineLimit(1).minimumScaleFactor(0.75)
                if localSky && event.startsAt > .now && event.published {
                    ViewThatFits(in: .horizontal) {
                        Text(event.startsAt, style: .relative).font(.caption.bold().monospacedDigit()).fixedSize()
                        Color.clear.frame(width: 0, height: 0)
                    }
                }
            }.padding(.horizontal,10).padding(.vertical,6).background(.black.opacity(0.46),in:Capsule())
                .padding(.trailing, localSky ? 100 : 0).frame(minHeight: localSky ? 44 : 0)
            if localSky { Spacer(minLength: 4) }
            Text(event.name.isEmpty ? "Mon événement" : event.name)
                .font(.system(compact ? .title2 : .largeTitle,design:event.appearance.design,weight:.bold))
                .lineLimit(type.isAccessibilitySize && localSky ? 3 : 2)
                .minimumScaleFactor(0.78).padding(.trailing,localSky ? 0 : 65)
                .fixedSize(horizontal:false, vertical:true)
            VStack(alignment:.leading,spacing:5) {
                Label(event.startsAt.formatted(.dateTime.weekday(.abbreviated).day().month(.wide).hour().minute().locale(Locale(identifier:"fr_FR"))),systemImage:"calendar")
                Label(event.venue.isEmpty ? "Lieu à préciser" : event.venue,systemImage:"mappin.and.ellipse").lineLimit(2)
            }.font(.subheadline.weight(.medium)).foregroundStyle(.white.opacity(0.9)).shadow(radius:3)
        }
        .multilineTextAlignment(.leading)
        .foregroundStyle(.white)
        .padding(.horizontal,18).padding(.top,localSky ? 12 : 15).padding(.bottom,localSky ? 20 : 15)
        .frame(maxWidth:.infinity,minHeight:compact ? 144 : localSky ? homeHeight:154,alignment:localSky ? .topLeading : .leading)
        .background {
            Group {
                if localSky { Panorama(event:event,distance:depth,selected:selected) }
                else { Landscape(event:event,live:!compact || preview) }
            }
                .overlay(BrandMark(identity:event.appearance))
                .id(event.art)
                .transition(.opacity)
        }
        .overlay(alignment:.top) { LinearGradient(colors:[event.identityColor.opacity(max(0,depth)*0.24),.clear],startPoint:.top,endPoint:.bottom).allowsHitTesting(false) }
        .clipShape(RoundedRectangle(cornerRadius:embedded ? 0 : 22,style:.continuous))
    }
}

struct EventPicker: View {
    @Environment(Desk.self) private var desk
    var all: Binding<Bool>?
    var body: some View {
        Menu {
            if let all {
                Button("Tous les événements") { all.wrappedValue = true }
            }
            ForEach(desk.data.events) { e in
                Button {
                    all?.wrappedValue = false
                    desk.activeID = e.id
                } label: {
                    if desk.activeID == e.id && all?.wrappedValue != true { Label(e.name,systemImage:"checkmark") }
                    else { Text(e.name) }
                }
            }
        } label: {
            HStack(spacing:12) {
                Image(systemName:"calendar").foregroundStyle(Color.ice)
                Text(all?.wrappedValue == true ? "Tous les événements" : desk.event?.name ?? "Choisir un événement")
                    .font(.headline).foregroundStyle(.white).lineLimit(1)
                Spacer()
                Image(systemName:"chevron.up.chevron.down").font(.caption.bold()).foregroundStyle(.secondary)
            }.frame(minHeight:52).padding(.horizontal,16).panel(16)
        }.buttonStyle(.plain)
    }
}
