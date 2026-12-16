import SwiftUI
import CryptoKit

enum EchoMotion {
    static var constrained:Bool {
        let p=ProcessInfo.processInfo
        return p.isLowPowerModeEnabled || p.thermalState == .serious || p.thermalState == .critical
    }
}
struct EchoSettings: Codable,Hashable {
    var queue:Bool?
    var welcome="", audio="", surprise="", dedication="", questions=[String]()
}
extension Event {
    var echo:EchoSettings {
        get { appearance.echo ?? EchoSettings() }
        set { appearance.echo=newValue }
    }
}
struct EchoInspector:View {
    @Environment(Desk.self) private var desk
    let event:Event
    @State private var section=0
    var body:some View {
        List {
            Text(event.name).font(.title2.bold())
            Picker("Inspecteur",selection:$section){
                Text("Suivi").tag(0)
                Text("Journal").tag(1)
            }.pickerStyle(.segmented)
            if section==0 {
                Text(event.ticketDates)
                Label(event.venue,systemImage:"mappin")
                ForEach([Status.accepted,.pending],id:\.rawValue) { s in
                    LabeledContent(s.label,value:String(desk.count(s)))
                }
                LabeledContent("Présences",value:String(desk.people.reduce(0){$0+$1.arrived}))
                Button("Demandes en attente"){desk.filter = .pending; desk.tab=2}
            } else {
                ForEach(desk.feed.prefix(25)) { a in
                    VStack(alignment:.leading){Text(a.label);Text(a.createdAt,style:.time).font(.caption).foregroundStyle(.secondary)}
                }
            }
        }
    }
}

struct EchoStudio:View {
    @Binding var event:Event
    @State private var step=0
    @State private var flip=false
    @Environment(\.accessibilityReduceMotion) private var reduced
    @AppStorage("echoMotion") private var motion=1
    let stages=["Invitation","Billet","Sur place","Souvenir"]
    private var animated:Bool { !reduced && motion>0 && !EchoMotion.constrained }
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:18) {
                Picker("Moment",selection:$step) {
                    ForEach(stages.indices,id:\.self){Text(stages[$0]).tag($0)}
                }.pickerStyle(.segmented)
                ZStack {
                    Panorama(event:event).allowsHitTesting(false)
                    LinearGradient(colors:[.black.opacity(0.12),.black.opacity(0.76)],startPoint:.top,endPoint:.bottom)
                    VStack(spacing:14) {
                        Text(["J − 7","CONFIRMATION","JOUR J","J + 1"][step]).tracking(3).font(.caption.bold())
                        scene
                    }.padding(14).id(step).transition(animated ? .opacity.combined(with:.scale(scale:0.94)) : .opacity)
                }.frame(minHeight:328).clipShape(RoundedRectangle(cornerRadius:30))
                .animation(animated ? .smooth(duration:0.4) : nil,value:step)
                Text("Simulation avec Jade Roy, données fictives. Aucun billet émis.").font(.caption).foregroundStyle(.secondary)
                VStack(alignment:.leading,spacing:14) {
                    Label("Invitation",systemImage:"envelope.open").font(.headline)
                    TextField("Mot d’accueil public",text:$event.echo.welcome,axis:.vertical)
                    TextField("Lien audio HTTPS public",text:$event.echo.audio).keyboardType(.URL).textInputAutocapitalization(.never)
                    Toggle("Priorité tournante · 15 min",isOn:Binding(get:{event.echo.queue == true},set:{event.echo.queue=$0}))
                    Text("La priorité est indicative. Vous gardez la décision d’accepter chaque demande.").font(.caption).foregroundStyle(.secondary)
                    Text("Questions facultatives").bold()
                    ForEach(["Repas","Allergies","Transport","Hébergement"],id:\.self){key in
                        Toggle(key,isOn:Binding(get:{event.echo.questions.contains(key)},set:{ yes in
                            if yes {
                                if event.question.clean.isEmpty {event.question="Informations pratiques"}
                                event.echo.questions.append(key)
                            } else {event.echo.questions.removeAll{$0==key}}
                        }))
                    }
                    Divider()
                    Text("Billet et souvenir").font(.headline)
                    Picker("Matière",selection:$event.appearance.material) {
                        ForEach(Array(Set(Identity.finishes)).sorted(),id:\.self){Text($0)}
                    }
                    TextField("Surprise à gratter",text:$event.echo.surprise,axis:.vertical)
                    TextField("Dédicace commune après le passage",text:$event.echo.dedication,axis:.vertical)
                    Text("Le grattage est décoratif. N’inscrivez aucun code confidentiel. Enregistrez l’événement pour publier.").font(.caption).foregroundStyle(.secondary)
                }.textFieldStyle(.roundedBorder).padding().panel()
            }.padding()
        }.navigationTitle("Studio Écho").navigationBarTitleDisplayMode(.inline)
    }
    @ViewBuilder private var scene:some View {
        switch step {
        case 0:
            Image(systemName:"envelope.open.fill").font(.largeTitle).foregroundStyle(LensPalette.champagne)
            Text(event.name).font(.system(.largeTitle,design:.serif).italic())
            Text(event.echo.welcome.isEmpty ? event.intro : event.echo.welcome).lineLimit(4)
            Text(event.ticketDates).font(.subheadline)
        case 1:
            AdmissionPass(event:event,name:"Jade Roy",seats:1,token:nil)
            if !event.echo.surprise.isEmpty {EchoScratch(message:event.echo.surprise)}
        case 2:
            Text("Bonsoir, Jade").font(.system(.title,design:.serif).italic())
            Text(event.venue).font(.headline)
            Text(event.entryFields.access+" · Table 12")
            Text(event.program).lineLimit(4)
        default:
            Button {
                withAnimation(animated ? .smooth : nil) {flip.toggle()}
            } label:{
                VStack(spacing:10){
                    if !flip {Landscape(event:event,live:false).frame(height:95).clipped()}
                    Text(flip ? (event.echo.dedication.isEmpty ? "Merci d’avoir été là, Jade." : event.echo.dedication) : event.name)
                        .font(.system(.title2,design:.serif).italic())
                    Text("N° 0042   ·   "+event.passDate).font(.caption.monospaced())
                }.foregroundStyle(.black).padding(14).frame(maxWidth:.infinity,minHeight:184)
                .background(Color(ticketRGB:"fff4df")).rotationEffect(.degrees(flip ? 2 : -3))
            }.buttonStyle(.plain)
            Text("Retourner la carte").font(.caption)
        }
    }
}
struct EchoScratch:View {
    let message:String
    @State private var revealed=Set<Int>()
    @State private var open=false
    var body:some View {
        Button { open=true } label:{
            Text(message).multilineTextAlignment(.center).padding(12).frame(maxWidth:.infinity,minHeight:56)
            .foregroundStyle(.white).background(.black.opacity(0.65))
            .overlay {
                if !open {
                    GeometryReader { geo in
                        HStack(spacing:0){
                            ForEach(0..<24,id:\.self){n in
                                Rectangle().fill(LinearGradient(colors:[.white,.gray,LensPalette.champagne],startPoint:.top,endPoint:.bottom)).opacity(revealed.contains(n) ? 0 : 1)
                            }
                        }.overlay {if revealed.isEmpty {Text("Gratter la surprise").bold().foregroundStyle(.black)}}
                        .contentShape(Rectangle()).gesture(DragGesture(minimumDistance:3).onChanged{value in
                            let x=Int(24*value.location.x/max(1,geo.size.width))
                            for n in (x-1)...(x+1) where (0..<24).contains(n) {revealed.insert(n)}
                            if revealed.count>13 {open=true}
                        })
                    }
                }
            }.clipShape(RoundedRectangle(cornerRadius:14))
        }.buttonStyle(.plain).accessibilityLabel(open ? message : "Révéler la surprise")
    }
}

struct EchoStars:View {
    let color:Color
    @Environment(\.accessibilityReduceMotion) private var reduced
    @AppStorage("echoMotion") private var motion=1
    @State private var expanded=false
    var body:some View {
        Label("Capacité atteinte",systemImage:"sparkles").font(.headline)
            .frame(maxWidth:.infinity).padding().background {
                GeometryReader { geo in
                    ForEach(0..<16,id:\.self){n in
                        Image(systemName:"sparkle").font(.caption2).foregroundStyle(color)
                            .position(x:geo.size.width*(expanded ? Double((n*37)%97)/100 : 0.5),y:expanded ? (n%2==0 ? 4:geo.size.height-5):geo.size.height/2)
                    }
                }.accessibilityHidden(true)
            }.onAppear{withAnimation(reduced || motion==0 || EchoMotion.constrained ? nil : .spring(duration:0.75)){expanded=true}}
    }
}
