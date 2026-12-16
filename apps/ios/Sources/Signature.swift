import SwiftUI

enum Ambiance: String, CaseIterable {
    case automatic = "Adaptative", black = "Noir absolu", gold = "Champagne", silver = "Argent", sunset = "Coucher de soleil", mono = "Monochrome"
    case obsidian="Obsidian", nebula="Nebula", solstice="Solstice", chrome="Chrome", eden="Eden"
    func color(_ event: Event?) -> Color {
        switch self {
        case .automatic: event?.identityColor ?? .ice
        case .gold: LensPalette.champagne
        case .obsidian: Color(ticketRGB:"e7e3de")
        case .nebula: Color(ticketRGB:"cfafff")
        case .solstice: Color(ticketRGB:"ffae85")
        case .chrome: Color(ticketRGB:"dce8f8")
        case .eden: Color(ticketRGB:"96e9bd")
        case .silver: Color(ticketRGB:"ced9e6")
        case .sunset: Color(ticketRGB:"ffa68a")
        default: .white
        }
    }
}

struct Panorama: View {
    @Environment(Desk.self) private var desk
    let event: Event
    var distance: CGFloat = 0
    var selected = true
    @AppStorage("echoMotion") private var motion=1
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.scenePhase) private var phase
    var body: some View {
        let moving = selected && !reduced && motion>0 && !EchoMotion.constrained && phase == .active && desk.tab == 0 && event.motion != 0
        Landscape(event:event, live:moving, localSky:true)
            .scaleEffect(moving ? 1.12 : 1)
            .offset(y:moving ? distance * 9 : 0)
            .overlay {
                TimelineView(.animation(minimumInterval:1/24,paused: !moving)) { time in
                    Canvas { ctx,size in
                        let t = moving ? time.date.timeIntervalSinceReferenceDate : 0
                        let hour = Calendar.current.component(.hour, from:time.date)
                        let night = hour < 7 || hour >= 19
                        for i in 0..<4 {
                            let a = Double(i)
                            let x = size.width * (0.53 + 0.13*a + sin(t/12 + a)*0.18)
                            let y = size.height * (0.14 + a*0.07)
                            let point = CGPoint(x:x,y:y)
                            let r = size.width * (0.23 + a * 0.025)
                            let ink = i == 0 ? event.identityColor : (night ? Color.indigo : LensPalette.champagne)
                            ctx.fill(Path(ellipseIn:CGRect(x:x-r,y:y-r,width:r*2,height:r*2)),
                                with:.radialGradient(Gradient(colors:[ink.opacity(0.18),.clear]),center:point,startRadius:0,endRadius:r))
                        }
                        if night {
                            for i in 1...34 {
                                let x = size.width * CGFloat(i*79%103)/103
                                let y = size.height * CGFloat(i*23%71)/100
                                let r = CGFloat(i%3+1)*0.7
                                ctx.fill(Path(ellipseIn:CGRect(x:x,y:y,width:r,height:r)),with:.color(.white.opacity(0.48+0.33*sin(t+Double(i)))))
                            }
                        }
                    }
                }.offset(y:moving ? distance * -14 : 0).blendMode(.screen)
            }.overlay{AuraSky(moving:moving)}.clipped().allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct SignatureTab: View {
    let name: String
    let icon: String
    let selected: Bool
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body: some View {
        Label { Text(name) } icon: {
            Image(systemName:icon).symbolEffect(.bounce,options:.nonRepeating,value:selected && !reduced)
        }
    }
}
