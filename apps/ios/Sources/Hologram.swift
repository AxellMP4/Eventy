import SwiftUI

struct EagleSeal: View {
    let angle: Double
    var body: some View {
        GeometryReader { box in
        ZStack {
            Circle().fill(AngularGradient(colors:["c6fbff","ffb9f1","ffffc7","7edfff","e0bdff","c6fbff"].map { Color(ticketRGB:$0) },center:.center))
                .rotationEffect(.degrees(angle))
            ForEach(0..<9,id:\.self) { i in
                Circle().strokeBorder(.black.opacity(0.23),lineWidth:0.35).padding(CGFloat(i)*1.95)
            }
            Image("Emblem").renderingMode(.original).resizable().scaledToFit()
                .frame(width:38,height:38).clipShape(Circle())
        }.frame(width:66,height:66)
        .scaleEffect(box.size.width/66)
        .position(x:box.size.width/2,y:box.size.height/2)
        }
        .accessibilityHidden(true)
    }
}

struct PrismaticInk: View {
    let d: CGSize
    var body: some View {
        Canvas { context,size in
            let focus = 0.63 + d.width * 0.32 + d.height * 0.16
            var lines = Path()
            for x in stride(from:-size.height,to:size.width,by:3) {
                lines.move(to:CGPoint(x:x+size.height*0.68,y:0))
                lines.addLine(to:CGPoint(x:x,y:size.height))
            }
            context.stroke(lines,with:.color(.white.opacity(0.09)),lineWidth:0.5)
            let colors: [Color] = [.clear,.cyan.opacity(0.14),.pink.opacity(0.18),.yellow.opacity(0.14),.mint.opacity(0.14),.clear]
            let a = (focus-0.18) * size.width
            let band = Gradient(colors:colors)
            context.fill(Path(CGRect(origin:.zero,size:size)),with:.linearGradient(band,startPoint:CGPoint(x:a-size.width*0.32,y:0),endPoint:CGPoint(x:a+size.width*0.14,y:size.height*0.42)))
            for i in 1...62 {
                let x = CGFloat(i*137%317)/317, y = CGFloat(i*103%239)/239
                let t = max(0,1-abs(x+y*0.26-focus)*6)
                if t < 0.02 || (x < 0.69 && y < 0.6) || (y > 0.74 && y < 0.91) { continue }
                let radius = t * (i%5 == 0 ? size.width*0.021 : size.width*0.006)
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

struct Keepsake: View {
    let event:Event
    var time:Date?
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var stamped=false
    var body: some View {
        HStack(spacing:0) {
            TicketArt(event:event).frame(minHeight:118).overlay(alignment:.bottomLeading) { Text(event.name).font(.headline).padding(12).shadow(radius:2) }
            VStack(spacing:8) {
                Image(systemName:"ticket.fill")
                Text(time == nil ? "ARCHIVE" : "VALIDÉ").font(.caption.bold())
                Text((time ?? event.startsAt).eventyTime).font(.caption.monospaced())
            }.multilineTextAlignment(.center).padding(10).frame(width:112)
             .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(style:StrokeStyle(lineWidth:1,dash:[4,3])))
             .foregroundStyle(event.ticketAccent).rotationEffect(.degrees(-5)).padding(9)
             .scaleEffect(stamped || reduced || time==nil ? 1:1.55)
             .opacity(stamped || reduced || time==nil ? 1:0)
             .onAppear{withAnimation(reduced ? nil:.spring(duration:0.39,bounce:0.3)){stamped=true}}
        }.background(Color(ticketRGB:event.ticketTheme.base)).clipShape(RoundedRectangle(cornerRadius:time == nil ? 0 : 20))
    }
}
