import SwiftUI
import AVFoundation

struct Station:Decodable {
    var badge:String?
    var traffic:[String:Int] = [:]
}
struct GateNote:Identifiable {
    let id=UUID()
    let date=Date.now
    let result:Entry
    let door:String
}
extension Entry {
    var light:Color {
        switch result {
        case "valid":vip == true ? .purple : .mint
        case "exit": .mint
        case "already_used","transfer","overflow","uncertain": .orange
        case "wrong_event": .cyan
        case "network": .gray
        default: .red
        }
    }
}
struct PulseLens:View {
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var animate=false
    var body:some View {
        GeometryReader { geo in
            let side=min(geo.size.width,geo.size.height)*0.82
            ZStack {
                ForEach(0..<4) { i in
                    Path { p in
                        p.move(to:CGPoint(x:0,y:42))
                        p.addArc(tangent1End:.zero,tangent2End:CGPoint(x:42,y:0),radius:24)
                        p.addLine(to:CGPoint(x:42,y:0))
                    }.stroke(.mint,style:StrokeStyle(lineWidth:4,lineCap:.round))
                        .rotationEffect(.degrees(Double(i)*90))
                }
                if !reduced {
                    Capsule().fill(LinearGradient(colors:[.clear,.mint,.white,.mint,.clear],startPoint:.leading,endPoint:.trailing))
                        .frame(height:1.5).offset(y:side*(animate ? 0.4 : -0.4))
                        .animation(.easeInOut(duration:1.8).repeatForever(),value:animate)
                        .onAppear {animate=true}
                }
            }.frame(width:side,height:side).shadow(color:.mint,radius:8)
                .position(x:geo.size.width/2,y:geo.size.height/2)
        }.allowsHitTesting(false).accessibilityHidden(true)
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
        HStack(spacing:8) {
            key(paused ? "Reprendre" : "Suspendre",paused ? "play.fill":"pause.fill"){paused.toggle()}
            key("Lampe",torch ? "flashlight.on.fill":"flashlight.off.fill"){torch.toggle()}
            key("Cinq derniers passages","clock.arrow.circlepath"){history=true}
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
            } label:{Image(systemName:"slider.horizontal.3").frame(width:44,height:44).liquid()}.accessibilityLabel("Options de contrôle")
            key(immersive ? "Réduire":"Plein écran",immersive ? "arrow.down.right.and.arrow.up.left":"arrow.up.left.and.arrow.down.right"){immersive.toggle()}
        }.environment(\.layoutDirection,left ? .rightToLeft:.leftToRight)
        .foregroundStyle(.white).font(.body.bold())
    }
    var body:some View {
        if #available(iOS 26,*) { GlassEffectContainer(spacing:9) {keys} } else {keys}
    }
    func key(_ title:String,_ symbol:String,_ action:@escaping ()->Void)->some View {
        Button(action:action){Image(systemName:symbol).frame(width:44,height:44).liquid()}.accessibilityLabel(title)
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
            Landscape(event:event,live:false)
            LinearGradient(colors:[.black.opacity(0.35),.black.opacity(0.8)],startPoint:.top,endPoint:.bottom)
            PulseLens()
            Image(systemName:"qrcode.viewfinder").font(.system(size:74,weight:.ultraLight)).foregroundStyle(.white.opacity(0.85))
            VStack {
                HStack {Label("DÉMO",systemImage:"circle.fill").foregroundStyle(.mint);Spacer();Text("Caméra éteinte")}
                    .font(.caption.bold()).padding(.horizontal,16).frame(height:38).liquid()
                Spacer()
                Text("Choisissez un invité ci-dessous").font(.caption.bold()).padding(10).liquid()
            }.padding(12)
        }.frame(height:275).clipShape(RoundedRectangle(cornerRadius:30)).accessibilityElement(children:.combine)
    }
}
