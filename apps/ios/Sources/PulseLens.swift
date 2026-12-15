import SwiftUI
import AVFoundation

struct Station:Decodable {
    var inside,duplicates:Int?
    var badge:String?
    var traffic:[String:Int] = [:]
}
struct GateNote:Identifiable {
    let id=UUID()
    let date=Date.now
    let result:Entry
    let door:String
}
enum LensPalette {
    static let champagne = Color(red:1,green:0.844,blue:0.625)
    static let ivory = Color(red:1,green:0.974,blue:0.925)
    static let charcoal = Color(red:0.078,green:0.073,blue:0.071)
    static let lime = Color(red:0.74,green:0.93,blue:0.50)
}

extension Entry {
    var light:Color {
        switch result {
        case "valid": vip == true ? LensPalette.champagne : LensPalette.lime
        case "exit": LensPalette.ivory
        case "already_used","transfer","overflow","uncertain": .orange
        case "wrong_event": Color(red:1,green:0.62,blue:0.78)
        case "network": .secondary
        default: Color(red:1,green:0.40,blue:0.34)
        }
    }
    var lensSymbol:String {
        switch result {
        case "valid": vip == true ? "star.fill":"checkmark"
        case "exit": "arrow.up.right"
        case "already_used": "clock.arrow.circlepath"
        case "transfer": "link"
        case "network": "wifi.slash"
        case "wrong_event": "calendar.badge.exclamationmark"
        case "overflow","uncertain": "exclamationmark"
        default: "xmark"
        }
    }
}

private struct Sweep:View {
    @State private var far=false
    let side:CGFloat
    var body:some View {
        let beam=LinearGradient(colors:[.clear,LensPalette.champagne,LensPalette.ivory,LensPalette.champagne,.clear],startPoint:.leading,endPoint:.trailing)
        Capsule().fill(beam).frame(width:side*0.94,height:1.3)
            .background {Capsule().fill(beam).frame(height:8).blur(radius:7).opacity(0.65)}
            .offset(y:side*(far ? 0.39 : -0.39))
            .onAppear {withAnimation(.easeInOut(duration:2.35).repeatForever(autoreverses:true)){far=true}}
    }
}

struct PulseLens:View {
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body:some View {
        GeometryReader { geo in
            let side=min(geo.size.width,geo.size.height)*0.84
            let radius=min(34,side*0.13)
            ZStack {
                RoundedRectangle(cornerRadius:radius,style:.circular)
                    .strokeBorder(.white.opacity(0.25),lineWidth:0.75)
                ForEach(0..<4) { i in
                    Path { p in
                        let arm=side*0.19
                        p.move(to:CGPoint(x:0,y:arm))
                        p.addArc(tangent1End:.zero,tangent2End:CGPoint(x:arm,y:0),radius:radius)
                        p.addLine(to:CGPoint(x:arm,y:0))
                    }
                    .stroke(LensPalette.ivory,style:StrokeStyle(lineWidth:3.3,lineCap:.round))
                    .shadow(color:.black.opacity(0.7),radius:3,y:1)
                    .rotationEffect(.degrees(Double(i)*90))
                    Capsule().fill(LensPalette.champagne)
                        .frame(width:14,height:2).offset(y:-side/2).rotationEffect(.degrees(Double(i)*90))
                }
                if !reduced {Sweep(side:side)}
            }.frame(width:side,height:side)
                .position(x:geo.size.width/2,y:geo.size.height/2)
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct GateHeader:View {
    @Environment(Desk.self) private var desk
    let online:Bool
    let locked:Bool
    var body:some View {
        Menu {
            ForEach(desk.data.events){event in
                Button {desk.activeID=event.id} label:{
                    if event.id==desk.activeID {Label(event.name,systemImage:"checkmark")}
                    else {Text(event.name)}
                }
            }
        } label:{
            HStack(spacing:10){
                VStack(alignment:.leading,spacing:4){
                    Label(desk.demo ? "SIMULATION" : online ? "EN LIGNE":"HORS LIGNE",
                          systemImage:desk.demo ? "theatermasks":online ? "wifi":"wifi.slash")
                        .font(.caption2.weight(.bold)).tracking(1.45).foregroundStyle(LensPalette.champagne)
                    Text(desk.event?.name ?? "Événement").font(.title2.bold()).lineLimit(2)
                }
                Spacer()
                Image(systemName:"chevron.up.chevron.down").font(.subheadline.bold())
                    .frame(width:44,height:44).liquid(.black.opacity(0.24))
            }.foregroundStyle(LensPalette.ivory).multilineTextAlignment(.leading).contentShape(Rectangle())
        }.disabled(locked).accessibilityHint("Changer d’événement")
    }
}

struct GateSeal:View {
    let entry:Entry
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var marked=false
    var body:some View {
        ZStack {
            Circle().fill(entry.light.opacity(0.13))
            if !reduced && entry.result=="valid" {
                Circle().stroke(entry.light,lineWidth:2).scaleEffect(marked ? 1.65:0.7).opacity(marked ? 0:0.9)
            }
            Circle().trim(from:0,to:marked ? 1:0).stroke(entry.light,style:StrokeStyle(lineWidth:2,lineCap:.round))
                .rotationEffect(.degrees(-90))
            Image(systemName:entry.lensSymbol).font(.system(size:33,weight:.semibold))
                .foregroundStyle(entry.light).scaleEffect(marked ? 1:0.75)
        }.frame(width:82,height:82).shadow(color:entry.light.opacity(0.18),radius:16)
        .keyframeAnimator(initialValue:0.0,trigger:marked) { [reduced] v,x in v.offset(x:reduced || entry.result=="valid" || entry.result=="exit" ? 0:x) } keyframes:{_ in
            LinearKeyframe(-5,duration:0.05)
            LinearKeyframe(5,duration:0.07)
            LinearKeyframe(0,duration:0.09)
        }
        .onAppear {withAnimation(reduced ? nil:.smooth(duration:0.38)){marked=true}}
        .accessibilityHidden(true)
    }
}
struct LensTools:View {
    @Binding var paused:Bool
    @Binding var torch:Bool
    @Binding var history:Bool
    @Binding var left:Bool
    @Binding var festival:Bool
    @Binding var burst:Bool
    @Binding var privacy:Bool
    @Binding var immersive:Bool
    @Binding var oled:Bool
    @Binding var count:Int
    let signal:()->Void
    private var keys:some View {
        HStack(spacing:6) {
            key("Lampe",torch ? "flashlight.on.fill":"flashlight.off.fill",active:torch){torch.toggle()}
            key("Cinq derniers passages","clock.arrow.circlepath"){history=true}
            Button {paused.toggle()} label:{
                Image(systemName:paused ? "play.fill":"pause.fill")
                    .font(.title3.bold()).foregroundStyle(Color.black).frame(width:56,height:56)
                    .background(LensPalette.ivory,in:Circle())
                    .overlay { Circle().strokeBorder(.black.opacity(0.16),lineWidth:1).padding(4) }
            }.accessibilityLabel(paused ? "Reprendre":"Suspendre")
            Menu {
                Toggle("Rafale",isOn:$burst)
                Toggle("Grand affichage",isOn:$festival)
                Toggle("Main gauche",isOn:$left)
                Toggle("Noir OLED",isOn:$oled)
                Toggle("Masquer les noms",isOn:$privacy)
                Picker("Places à la prochaine entrée",selection:$count) {
                    Text("Tout le groupe restant").tag(0)
                    ForEach(1...10,id:\.self){Text("\($0) place(s)").tag($0)}
                }
                Button("Signaler un incident",systemImage:"exclamationmark.triangle",action:signal)
            } label:{Image(systemName:"slider.horizontal.3").frame(width:44,height:44).liquid(.black.opacity(0.27))}.accessibilityLabel("Options de contrôle")
            key(immersive ? "Réduire":"Plein écran",immersive ? "arrow.down.right.and.arrow.up.left":"arrow.up.left.and.arrow.down.right"){immersive.toggle()}
        }.environment(\.layoutDirection,left ? .rightToLeft:.leftToRight)
        .foregroundStyle(.white).font(.body.bold())
    }
    var body:some View {
        if #available(iOS 26,*) { GlassEffectContainer(spacing:7) {keys} } else {keys}
    }
    func key(_ title:String,_ symbol:String,active:Bool=false,_ action:@escaping ()->Void)->some View {
        Button(action:action){
            Image(systemName:symbol).foregroundStyle(active ? LensPalette.champagne:LensPalette.ivory)
                .frame(width:44,height:44).liquid(active ? LensPalette.champagne.opacity(0.23):.black.opacity(0.27))
        }.accessibilityLabel(title)
    }
}
@MainActor func setLight(_ value:Bool)->Bool {
    guard let device=AVCaptureDevice.default(for:.video),device.hasTorch,device.isTorchAvailable else{return false}
    do {
        try device.lockForConfiguration()
        defer {device.unlockForConfiguration()}
        if value {try device.setTorchModeOn(level:0.65)} else {device.torchMode = .off}
        return true
    } catch {return false}
}

struct DemoLens:View {
    let event:Event
    var body:some View {
        ZStack {
            Landscape(event:event,live:false).saturation(0).contrast(1.1).blur(radius:2)
            LinearGradient(colors:[.black.opacity(0.54),Color(red:0.39,green:0.24,blue:0.105).opacity(0.36),.black.opacity(0.88)],startPoint:.topLeading,endPoint:.bottomTrailing)
            PulseLens().padding(.vertical,24)
            Image(systemName:"qrcode").font(.system(size:78,weight:.ultraLight)).foregroundStyle(LensPalette.ivory.opacity(0.83))
            VStack {
                HStack {Label("Caméra éteinte",systemImage:"camera.fill");Spacer();Text("DÉMO").tracking(1.7)}
                    .font(.caption.bold()).foregroundStyle(LensPalette.champagne)
                Spacer()
                Text("Choisissez un invité ci-dessous").font(.caption.bold()).foregroundStyle(LensPalette.ivory)
            }.padding(16)
        }.frame(height:300).clipShape(RoundedRectangle(cornerRadius:32))
            .overlay{RoundedRectangle(cornerRadius:32).strokeBorder(.white.opacity(0.12))}
            .accessibilityElement(children:.combine)
    }
}
