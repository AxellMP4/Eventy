import SwiftUI

struct EagleSeal: View {
    let angle: Double
    var body: some View {
        ZStack {
            Circle().fill(AngularGradient(colors:[.mint,.white,.pink,.yellow,.cyan,.purple,.mint],center:.center))
                .rotationEffect(.degrees(angle))
            ForEach(0..<4,id:\.self) { i in
                Circle().strokeBorder(.black.opacity(0.23),lineWidth:0.45).padding(CGFloat(i)*1.6)
            }
            Text("🦅").font(.system(size:20))
        }.frame(width:40,height:40).accessibilityHidden(true)
    }
}

struct PrismaticInk: View {
    let d: CGSize
    var body: some View {
        Canvas { context,size in
            let focus = 0.63 + d.width * 0.32 + d.height * 0.16
            var lines = Path()
            for x in stride(from:-size.height,to:size.width,by:3) {
                lines.move(to:CGPoint(x:x,y:0))
                lines.addLine(to:CGPoint(x:x+size.height,y:size.height))
            }
            context.stroke(lines,with:.color(.white.opacity(0.09)),lineWidth:0.5)
            let colors: [Color] = [.clear,.cyan.opacity(0.26),.pink.opacity(0.32),.yellow.opacity(0.25),.mint.opacity(0.25),.clear]
            let a = focus * size.width
            let band = Gradient(colors:colors)
            context.fill(Path(CGRect(origin:.zero,size:size)),with:.linearGradient(band,startPoint:CGPoint(x:a-95,y:0),endPoint:CGPoint(x:a+80,y:82)))
            for i in 1...62 {
                let x = CGFloat(i*137%317)/317, y = CGFloat(i*103%239)/239
                let t = max(0,1-abs(x+y*0.26-focus)*6)
                if t < 0.02 { continue }
                let radius = t * (i%5 == 0 ? 9 : 3.5)
                let cx = x*size.width, cy = y*size.height
                var star = Path()
                for j in 0..<8 {
                    let r = j.isMultiple(of:2) ? radius : radius*0.19
                    let angle = Double(j)*Double.pi/4
                    let point = CGPoint(x:cx+r*cos(angle),y:cy+r*sin(angle))
                    if j == 0 { star.move(to:point) } else { star.addLine(to:point) }
                }
                star.closeSubpath()
                context.fill(star,with:.color(.white.opacity(t)))
            }
        }.blendMode(.screen).allowsHitTesting(false).accessibilityHidden(true)
    }
}

private struct StubEdge: Shape {
    func path(in rect:CGRect) -> Path {
        Path { p in
            p.move(to:CGPoint(x:rect.midX,y:0))
            p.addLine(to:CGPoint(x:rect.midX,y:rect.height))
        }
    }
}

struct StubPass: View {
    let event:Event
    let name:String
    let seats:Int
    let token:String?
    let enlarge:(()->Void)?
    @Environment(\.dynamicTypeSize) private var size
    var body: some View {
        let color = event.ticketAccent
        let layout = size.isAccessibilitySize ? AnyLayout(VStackLayout(spacing:0)) : AnyLayout(HStackLayout(spacing:0))
        layout {
            VStack(alignment:.leading,spacing:0) {
                TicketArt(event:event)
                VStack(alignment:.leading,spacing:6) {
                    Text(event.ticketLabel.isEmpty ? "Billet personnel" : event.ticketLabel)
                        .font(.caption.bold()).tracking(1).textCase(.uppercase).foregroundStyle(color)
                    Text(name).font(.headline)
                    Text(event.ticketDates)
                    Text(event.venue.isEmpty ? "Lieu à préciser" : event.venue)
                    if seats > 1 { Text("Entrez ensemble").bold() }
                }.font(.footnote).padding(14).frame(maxWidth:.infinity,alignment:.leading)
            }.multilineTextAlignment(.leading)
            if !size.isAccessibilitySize {
                StubEdge().stroke(.white.opacity(0.5),style:StrokeStyle(lineWidth:1,dash:[4,4]))
                    .frame(width:1)
                    .overlay { VStack { Circle().offset(y:-8);Spacer();Circle().offset(y:8) }
                        .frame(width:16).blendMode(.destinationOut) }
            }
            VStack(spacing:12) {
                Text(seats == 1 ? "1 PLACE" : "\(seats) PLACES").font(.caption.bold()).foregroundStyle(color)
                if let token {
                    Button { enlarge?() } label: {
                        VStack(spacing:10) {
                            QR(value:token,margin:12)
                            Label("Agrandir",systemImage:"arrow.up.left.and.arrow.down.right").font(.caption.bold())
                        }
                    }.buttonStyle(.plain).accessibilityLabel("Agrandir le QR de " + name)
                } else {
                    Image(systemName:"qrcode").font(.system(size:58)).padding(8)
                        .foregroundStyle(.black).background(.white,in:RoundedRectangle(cornerRadius:10))
                    Text("Aperçu\nAucun accès").font(.caption)
                }
                Text("E V E N T Y").font(.caption2.monospaced())
            }.multilineTextAlignment(.center).padding(8).frame(width:size.isAccessibilitySize ? 210 : 116)
        }
        .foregroundStyle(.white).background(Color(ticketRGB:event.ticketTheme.base))
        .compositingGroup().clipShape(RoundedRectangle(cornerRadius:CGFloat(event.ticketRadius)))
        .shadow(color:color.opacity(0.2),radius:16,y:4)
    }
}

struct Keepsake: View {
    let event:Event
    var time:Date?
    var body: some View {
        HStack(spacing:0) {
            TicketArt(event:event)
            VStack(spacing:8) {
                Image(systemName:"ticket.fill")
                Text(time == nil ? "ARCHIVE" : "VALIDÉ").font(.caption.bold())
                Text((time ?? event.startsAt).eventyTime).font(.caption.monospaced())
            }.multilineTextAlignment(.center).padding(10).frame(width:112)
             .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(style:StrokeStyle(lineWidth:1,dash:[4,3])))
             .foregroundStyle(event.ticketAccent).rotationEffect(.degrees(-5)).padding(9)
        }.background(Color(ticketRGB:event.ticketTheme.base)).clipShape(RoundedRectangle(cornerRadius:20))
    }
}
