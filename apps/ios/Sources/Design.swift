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
            .toolbarBackground(Color.ink,for:.navigationBar)
    }
}

struct SearchBar: View {
    @Binding var query: String
    let placeholder: String
    var body: some View {
        HStack(spacing:10) {
            Image(systemName:"magnifyingglass").foregroundStyle(.secondary)
            TextField(placeholder,text:$query).autocorrectionDisabled().submitLabel(.search)
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName:"xmark.circle.fill").frame(width:38,height:44)
                }.accessibilityLabel("Effacer la recherche")
            }
        }.padding(.horizontal,16).frame(minHeight:48).panel(16)
    }
}

// L’illustration garde son point focal quelle que soit la largeur de la carte.
struct Horizon: View {
    let daylight: Bool
    var body: some View {
        Canvas { context,size in
            let w = size.width, h = size.height
            let sky = daylight ?
                [Color(red:0.06,green:0.2,blue:0.28),Color(red:0.25,green:0.65,blue:0.65),Color(red:1,green:0.81,blue:0.60)] :
                [Color(red:0.02,green:0.06,blue:0.20),Color(red:0.09,green:0.32,blue:0.72),Color(red:0.62,green:0.78,blue:1)]
            context.fill(Path(CGRect(origin:.zero,size:size)),with:.linearGradient(Gradient(colors:sky),
                startPoint:.zero,endPoint:CGPoint(x:0,y:h*0.73)))
            let center = CGPoint(x:w*0.805,y:h*0.35)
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
        .overlay {
            LinearGradient(stops:[.init(color:Color.ink.opacity(0.94),location:0),
                                  .init(color:Color.ink.opacity(0.76),location:0.42),
                                  .init(color:Color.ink.opacity(0.04),location:0.78)],
                           startPoint:.leading,endPoint:.trailing)
        }
        .overlay { LinearGradient(colors:[.clear,.black.opacity(0.35)],startPoint:.center,endPoint:.bottom) }
        .accessibilityHidden(true).allowsHitTesting(false)
    }
}

struct EventHero: View {
    let event: Event
    var compact = false
    var body: some View {
        VStack(alignment:.leading,spacing:9) {
            HStack(spacing:7) {
                Circle().fill(event.canScan ? Color.mint : Color.secondary).frame(width:7,height:7)
                Text(event.state.uppercased()).font(.caption2.weight(.bold)).tracking(1.3)
            }.padding(.horizontal,10).padding(.vertical,6).background(.black.opacity(0.36),in:Capsule())
            Text(event.name).font(.system(compact ? .title2 : .largeTitle,design:.rounded,weight:.bold))
                .lineLimit(2).minimumScaleFactor(0.78).padding(.trailing,65)
            VStack(alignment:.leading,spacing:5) {
                Label(event.startsAt.formatted(.dateTime.weekday(.abbreviated).day().month(.wide).hour().minute().locale(Locale(identifier:"fr_FR"))),systemImage:"calendar")
                Label(event.venue,systemImage:"mappin.and.ellipse").lineLimit(2)
            }.font(.subheadline.weight(.medium)).foregroundStyle(.white.opacity(0.9)).shadow(radius:3)
        }.padding(.horizontal,18).padding(.vertical,15).frame(maxWidth:.infinity,minHeight:compact ? 144 : 154,alignment:.leading)
        .background {
            if !event.cover.isEmpty, let data = Data(base64Encoded: event.cover), let image = UIImage(data: data) {
                GeometryReader { proxy in
                    Image(uiImage: image).resizable().scaledToFill()
                        .frame(width: proxy.size.width, height: proxy.size.height).clipped()
                        .overlay(LinearGradient(colors: [.black.opacity(0.22),.black.opacity(0.85)], startPoint:.top, endPoint:.bottom))
                }
            } else { Horizon(daylight:!event.published) }
        }
        .clipShape(RoundedRectangle(cornerRadius:Layout.radius))
        .panel()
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
