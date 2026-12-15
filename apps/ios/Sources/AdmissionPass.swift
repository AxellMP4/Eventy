import SwiftUI
import CryptoKit

extension Event {
    var usesStage: Bool {
        let scene = ticketScene
        return scene.cover.isEmpty && scene.art == 39
    }
    var stubBase:String {
        if usesStage { return "140d3a" }
        return ticketTheme.paper ? "181627" : ticketTheme.base
    }
    var passInk: Color { if let hex=look?.accent,!hex.isEmpty {return Color(ticketRGB:hex)};return ticketTheme.paper ? Color(ticketRGB:ticketTheme.base) : ticketAccent }
    var passDate: String {
        let zone = TimeZone(identifier:"Europe/Paris") ?? .current
        let date = startsAt.formatted(Date.FormatStyle(date:.long,time:.omitted,locale:Locale(identifier:"fr_FR"),timeZone:zone))
        let time = startsAt.formatted(Date.FormatStyle(date:.omitted,time:.shortened,locale:Locale(identifier:"fr_FR"),timeZone:zone))
        return date+" · "+time.replacingOccurrences(of:":",with:" h ")
    }
    var passYear: String {
        var calendar = Calendar(identifier:.gregorian)
        calendar.timeZone = TimeZone(identifier:"Europe/Paris") ?? .current
        return String(calendar.component(.year,from:startsAt)).suffix(2).description
    }
    var entryFields: (door:String?,access:String) {
        let pieces = ticketLabel.split(separator:"·").map { String($0).clean }
        let door = pieces.first { $0.lowercased().hasPrefix("porte ") }
        let access = pieces.filter { $0 != door }.joined(separator:" · ")
        return (door.map { String($0.dropFirst(6)).clean },access.isEmpty ? "Standard" : access)
    }
}

private struct PassCut: Shape {
    let radius:CGFloat
    func path(in r:CGRect) -> Path {
        let x = r.width*0.74, h = r.height, w = r.width
        let a = min(radius,h*0.23), notch = w*0.011
        var p = Path()
        p.move(to:CGPoint(x:a,y:0))
        p.addLine(to:CGPoint(x:x-notch,y:0))
        p.addArc(center:CGPoint(x:x,y:0),radius:notch,startAngle:.degrees(180),endAngle:.zero,clockwise:true)
        p.addLine(to:CGPoint(x:w-a,y:0))
        p.addArc(center:CGPoint(x:w-a,y:a),radius:a,startAngle:.degrees(-90),endAngle:.zero,clockwise:false)
        p.addLine(to:CGPoint(x:w,y:h-a))
        p.addArc(center:CGPoint(x:w-a,y:h-a),radius:a,startAngle:.zero,endAngle:.degrees(90),clockwise:false)
        p.addLine(to:CGPoint(x:x+notch,y:h))
        p.addArc(center:CGPoint(x:x,y:h),radius:notch,startAngle:.zero,endAngle:.degrees(-180),clockwise:true)
        p.addLine(to:CGPoint(x:a,y:h))
        p.addArc(center:CGPoint(x:a,y:h-a),radius:a,startAngle:.degrees(90),endAngle:.degrees(180),clockwise:false)
        p.addLine(to:CGPoint(x:0,y:a))
        p.addArc(center:CGPoint(x:a,y:a),radius:a,startAngle:.degrees(180),endAngle:.degrees(270),clockwise:false)
        p.closeSubpath()
        return p
    }
}

struct AdmissionPass: View {
    let event:Event
    let name:String
    let seats:Int
    let token:String?
    var still = false
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var engraved=false
    private var reference:String {
        guard let token else { return "0042" }
        let digest = Array(SHA256.hash(data:Data(token.utf8)).prefix(2))
        return String(format:"%04d",(Int(digest[0])*256+Int(digest[1]))%10000)
    }

    var body: some View {
        Color.clear.aspectRatio(670/288,contentMode:.fit)
            .overlay {
                GeometryReader { geo in
                    let w = geo.size.width
                    let unit = w/670
                    let height = geo.size.height
                    let split = w*0.74
                    ZStack(alignment:.topLeading) {
                        TicketArt(event:event,stationary:still).frame(width:split,height:height)
                            .overlay {if let model=event.appearance.pulse {PulseArtwork(model:model)}}
                            .overlay(alignment:.bottom) {
                                Text(String(repeating:"EVENTY  ·  "+reference+"  ✦  ",count:10)).font(.system(size:5*unit,design:.monospaced)).tracking(unit).lineLimit(1).foregroundStyle(.white.opacity(0.35)).padding(.bottom,5*unit)
                            }
                            .overlay { face(unit).allowsHitTesting(false) }
                        stub(unit)
                            .frame(width:w-split,height:height)
                            .background(LinearGradient(colors:[event.usesStage ? Color(ticketRGB:"321c70") : event.passInk.opacity(0.13),Color(ticketRGB:event.stubBase)],startPoint:.topLeading,endPoint:.bottomTrailing))
                            .offset(x:split)
                        Path { p in
                            p.move(to:CGPoint(x:split,y:10*unit))
                            p.addLine(to:CGPoint(x:split,y:height-10*unit))
                        }.stroke(.white.opacity(0.58),style:StrokeStyle(lineWidth:max(0.6,unit),dash:[5*unit,5*unit]))
                    }.frame(width:w,height:height,alignment:.topLeading)
                     .background(Color(ticketRGB:event.stubBase))
                     .overlay {
                         if event.ticketFoil { PassCut(radius:CGFloat(event.ticketRadius)*unit)
                             .stroke(LinearGradient(colors:[LensPalette.champagne,.clear,.white,.clear,LensPalette.champagne],startPoint:.topLeading,endPoint:.bottomTrailing),lineWidth:2*unit).allowsHitTesting(false) }
                     }
                     .clipShape(PassCut(radius:CGFloat(event.ticketRadius)*unit))
                     .shadow(color:event.passInk.opacity(0.4),radius:0,y:2*unit)
                     .shadow(color:.black.opacity(0.4),radius:9*unit,y:9*unit)
                     .foregroundStyle(.white)
                     .multilineTextAlignment(.leading)
                }
            }
            .onAppear{withAnimation(reduced || still ? nil:.smooth(duration:0.6)){engraved=true}}
            .accessibilityElement(children:.ignore)
            .accessibilityLabel([event.name,name,event.passDate,event.venue,event.ticketLabel,"\(seats) place(s)",token == nil ? "Aperçu sans accès" : "Billet numéro "+reference].joined(separator:", "))
    }

    private func face(_ u:CGFloat) -> some View {
        let fields = event.entryFields
        return VStack(alignment:.leading,spacing:0) {
            Text("EVENTY / LIVE "+event.passYear)
                .font(.system(size:12.5*u,weight:.bold)).tracking(2.1*u)
                .foregroundStyle(event.passInk)
            Text((event.name.isEmpty ? "Votre événement" : event.name).uppercased())
                .font(.system(size:61*u,weight:.bold).width(.compressed))
                .foregroundStyle(LinearGradient(colors:event.ticketFoil ? [.white,.white,event.passInk]:[.white,.white],startPoint:.topLeading,endPoint:.bottomTrailing))
                .shadow(color:.black.opacity(0.7),radius:0,y:1.6*u)
                .tracking(-1.6*u).lineLimit(1).minimumScaleFactor(0.33)
                .frame(width:350*u,height:77*u,alignment:.leading)
            Text(event.passDate).font(.system(size:18.5*u,weight:.bold))
                .lineLimit(1).minimumScaleFactor(0.72)
                .padding(.top,3*u)
            Text(event.venue.isEmpty ? "Lieu à préciser" : event.venue)
                .font(.system(size:15*u,weight:.medium)).lineLimit(1).minimumScaleFactor(0.72).padding(.top,7*u)
            Spacer(minLength:0)
            if !event.appearance.signature.isEmpty {
                Text(event.appearance.signature).font(.system(size:14*u,design:.serif).italic()).lineLimit(1).padding(.bottom,5*u)
            }
            HStack(alignment:.bottom,spacing:12*u) {
                field("INVITÉ",name,u).frame(maxWidth:(fields.door == nil ? 260 : 200)*u,alignment:.leading)
                Spacer(minLength:0)
                if let door = fields.door {
                    field("PORTE",door,u).frame(maxWidth:64*u,alignment:.leading)
                    Spacer(minLength:0)
                }
                field("ACCÈS",fields.access,u).layoutPriority(1).frame(maxWidth:(fields.door == nil ? 185 : 150)*u,alignment:.trailing)
            }
        }.padding(26*u).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
         .shadow(color:.black.opacity(0.35),radius:2*u,y:u)
    }

    private func field(_ title:String,_ value:String,_ u:CGFloat) -> some View {
        VStack(alignment:.leading,spacing:9*u) {
            Text(title).font(.system(size:11*u,weight:.medium)).tracking(1.5*u).foregroundStyle(event.passInk)
            Text(value).font(.system(size:16*u,weight:.semibold))
                .mask(alignment:.leading){Rectangle().scaleEffect(x:title=="INVITÉ" && !still && !reduced && !engraved ? 0:1,anchor:.leading)}
                .foregroundStyle(LinearGradient(colors:event.ticketFoil && title == "INVITÉ" ? [.white,LensPalette.champagne,.white] : [.white,.white],startPoint:.leading,endPoint:.trailing))
        }.lineLimit(1).minimumScaleFactor(0.62)
    }

    private func stub(_ u:CGFloat) -> some View {
        let demo = token == nil || token?.hasPrefix("DEMO-") == true
        return VStack(spacing:14*u) {
            Text("PASS · \(seats) "+(seats == 1 ? "PLACE" : "PLACES"))
                .font(.system(size:11.5*u,weight:.bold)).tracking(1.6*u)
            QR(value:token ?? "EVENTY-PREVIEW-0042",margin:14*u)
                .frame(width:134*u,height:134*u)
            Text("N° "+reference).foregroundStyle(LinearGradient(colors:[.white,LensPalette.champagne,.white],startPoint:.topLeading,endPoint:.bottomTrailing)).shadow(color:.black,radius:0,y:u).font(.system(size:13*u,design:.monospaced)).tracking(u)
            Text(demo ? "DÉMO" : "PERSONNEL").font(.system(size:11*u,weight:.bold)).tracking(1.7*u)
        }.lineLimit(1).minimumScaleFactor(0.75)
    }
}
