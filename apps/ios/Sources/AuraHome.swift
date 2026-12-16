import SwiftUI
import CoreMotion

struct AuraPress: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) var reduced
    @AppStorage("echoMotion") private var motion=1
    func makeBody(configuration:Configuration)->some View {
        let animate = !reduced && motion>0 && !EchoMotion.constrained
        configuration.label.scaleEffect(configuration.isPressed && animate ? 0.98:1)
            .offset(y:configuration.isPressed && animate && motion==2 ? -3:0)
            .opacity(configuration.isPressed ? 0.78:1)
            .animation(reduced ? nil:.spring(duration:0.22,bounce:0.21),value:configuration.isPressed)
    }
}

struct AuraSky:View {
    let moving:Bool
    @AppStorage("auraWeather") var weather="Ciel"
    @State private var offset=CGSize.zero
    var body:some View {
        TimelineView(.animation(minimumInterval:1/24,paused: !moving)) { clock in
            Canvas { c,s in
                let t=moving ? clock.date.timeIntervalSinceReferenceDate:0
                let w=s.width,h=s.height
                if weather=="Pluie" || weather=="Neige" {
                    for i in 1...58 {
                        let fast=weather=="Pluie"
                        let x=CGFloat(i*71%59)/59*w+sin(t+Double(i))*6
                        let y=(t*(fast ? 1:0.14)+Double(i)*0.313).truncatingRemainder(dividingBy:1)*h
                        c.fill(Path(ellipseIn:CGRect(x:x,y:y,width:fast ? 1:2,height:fast ? 9:2)),with:.color(.white.opacity(0.35)))
                    }
                }
                let phase=t.truncatingRemainder(dividingBy:11)
                if phase<1.6 && moving && weather=="Ciel" {
                    let a=CGPoint(x:w*(0.99-phase*0.25),y:h*(0.07+phase*0.23))
                    let b=CGPoint(x:a.x+w*0.12,y:a.y-h*0.11)
                    var p=Path();p.move(to:a);p.addLine(to:b)
                    c.stroke(p,with:.linearGradient(Gradient(colors:[.white.opacity(sin(phase*1.95)),.clear]),startPoint:a,endPoint:b),lineWidth:1.6)
                }
                if weather=="Reflets" {
                    for i in 1...21 {
                        let x=w*0.79+sin(t+Double(i))*12
                        let y=h*(0.69+Double(i)/80)
                        c.fill(Path(ellipseIn:CGRect(x:x,y:y,width:16+11*cos(t+Double(i)),height:1.3)),with:.color(.white.opacity(0.28)))
                    }
                }
            }.offset(offset)
        }.allowsHitTesting(false).accessibilityHidden(true)
        .task(id:moving) {
            guard moving else {offset = .zero;return}
            let motion=CMMotionManager()
            guard motion.isDeviceMotionAvailable else{return}
            motion.deviceMotionUpdateInterval=1/25
            motion.startDeviceMotionUpdates()
            defer {motion.stopDeviceMotionUpdates()}
            while !Task.isCancelled {
                try? await Task.sleep(for:.milliseconds(40))
                if let g=motion.deviceMotion?.gravity {
                    offset=CGSize(width:offset.width*0.84+g.x*3,height:offset.height*0.84+g.z*2)
                }
            }
        }
    }
}

struct AuraHome:View {
    @Environment(Desk.self) var desk
    @Environment(\.accessibilityReduceMotion) var reduced
    @Environment(\.dynamicTypeSize) var type
    let event:Event
    private struct Metrics:Decodable {
        var balance=0,tables=0,seats=0,photos=0
        var todo:String?
    }
    @State private var metrics:Metrics?
    @State private var editing=false
    @State private var pick:String?
    @AppStorage("auraOrder") private var order="Invités,Décompte,Activité,Budget,Tâches,Tables,Album,Présents,Inscriptions"
    @AppStorage("auraWide") private var wide=""
    @AppStorage("auraAuto") private var automatic=true
    @AppStorage("auraHidden") private var hidden=""
    @AppStorage("haptics") private var haptics=true
    var items:[String]{order.components(separatedBy:",")}
    private func list(_ value:String)->Set<String>{Set(value.split(separator:",").map(String.init))}
    private func toggle(_ key:String,_ value:String)->String {
        var set=list(value)
        if !set.insert(key).inserted {set.remove(key)}
        return set.sorted().joined(separator:",")
    }
    private func names(_ date:Date)->[String] {
        let showing=items.filter{!list(hidden).contains($0)}
        if !automatic || editing {return showing}
        let priority = event.archived || date>=event.endsAt ? ["Album","Activité","Budget","Invités"] : date>=event.startsAt ? ["Présents","Activité","Invités","Tables"] : Calendar.current.isDate(date,inSameDayAs:event.startsAt) ? ["Décompte","Tâches","Tables","Présents"]:["Invités","Décompte","Budget","Tâches"]
        return showing.filter{priority.contains($0)}
    }
    var body:some View {
        VStack(alignment:.leading,spacing:10) {
            HStack {
                Text(editing ? "Organiser les cartes":"Mon tableau").font(.headline)
                Spacer()
                Button(editing ? "Terminé":"Personnaliser") {editing.toggle()}.font(.subheadline)
            }
            if editing {
                Toggle("Adapter les cartes à la soirée",isOn:$automatic)
                Text("Maintenez une carte et déposez-la sur une autre. Le menu permet de l’agrandir ou de la masquer.").font(.footnote)
                Menu("Cartes masquées · \(list(hidden).count)") {
                    ForEach(items.filter{list(hidden).contains($0)},id:\.self){k in Button("Afficher "+k){hidden=toggle(k,hidden)}}
                }.disabled(hidden.isEmpty)
            }
            TimelineView(.periodic(from:.now,by:30)){ tick in
                let keys=names(tick.date)
                let columns=[GridItem(.adaptive(minimum:type.isAccessibilitySize ? 280:138),spacing:10)]
                LazyVGrid(columns:columns,spacing:10){
                    ForEach(keys.filter{!list(wide).contains($0)},id:\.self){key in tile(key,false,tick.date)}
                }
                ForEach(keys.filter{list(wide).contains($0)},id:\.self){key in tile(key,true,tick.date)}
            }
        }.padding(.vertical,8)
        .animation(reduced ? nil:.spring(duration:0.32),value:order)
        .sensoryFeedback(.selection,trigger:order){_,_ in haptics}
        .task(id:desk.tab){
            guard desk.tab==0,let client=desk.source as? Supabase else{return}
            do {
                let data=try await client.rpc("aura_home",["p_event":event.id.uuidString])
                if !Task.isCancelled {metrics=try JSONDecoder().decode(Metrics.self,from:data)}
            } catch {metrics=nil}
        }
        .sheet(item:Binding(get:{pick.map{Selection(name:$0)}},set:{pick=$0?.name})) { selection in
            NavigationStack {Coordination(event:event,initial:selection.name).toolbar{Button("Fermer"){pick=nil}}}
        }
    }
    private struct Selection:Identifiable {let name:String;var id:String{name}}
    private func tile(_ key:String,_ large:Bool,_ date:Date)->some View {
        let value=details(key,date)
        return Button {
            guard !editing else{return}
            switch key {
            case "Invités","Inscriptions":desk.filter=key=="Invités" ? .accepted:.pending;desk.tab=2
            case "Activité":desk.tab=4
            case "Présents":desk.tab=3
            case "Décompte":desk.tab=1
            case "Budget","Tâches":pick="Préparation"
            case "Tables":pick="Tables"
            default:pick="Direct"
            }
        } label:{
            VStack(alignment:.leading,spacing:8) {
                Label(key,systemImage:value.0).font(.caption.bold()).foregroundStyle(event.passInk)
                Text(value.1).font(.system(large ? .title2:.headline,design:.rounded,weight:.bold)).monospacedDigit().contentTransition(.numericText()).lineLimit(large ? 3:2).minimumScaleFactor(0.78)
                if large {Text(value.2).font(.caption).foregroundStyle(.secondary)}
            }.frame(maxWidth:.infinity,minHeight:large ? 94:62,alignment:.leading).padding(14).panel(20)
        }.foregroundStyle(.white).buttonStyle(AuraPress())
        .contextMenu {
            Button(large ? "Réduire":"Agrandir"){wide=toggle(key,wide)}
            Button("Masquer"){hidden=toggle(key,hidden)}
            Button("Placer en tête"){order=([key]+items.filter{$0 != key}).joined(separator:",")}
        }.draggable("aura-"+key)
        .dropDestination(for:String.self) { payload,_ in
            guard let from=items.firstIndex(where:{"aura-"+$0==payload.first}),let to=items.firstIndex(of:key) else{return false}
            var next=items;next.swapAt(from,to);order=next.joined(separator:",");return true
        }
    }
    private func details(_ key:String,_ date:Date)->(String,String,String) {
        let p=metrics ?? Metrics()
        let n=desk.people.filter{$0.status == .accepted}.reduce(0){$0+$1.seats}
        let waiting=desk.count(.pending)
        let ready=desk.demo || metrics != nil
        switch key {
        case "Invités":return ("person.2","\(n) places","\(waiting) demandes en attente")
        case "Décompte":
            let t=Int(event.startsAt.timeIntervalSince(date)/60)
            return ("clock",date>=event.endsAt ? "Terminé":date>=event.startsAt ? "En cours":t>1440 ? "J − \(t/1440)":"\(t/60) h \(t%60) min",event.passDate)
        case "Budget":
            let balance=p.balance
            return ("eurosign.circle",ready ? (Double(balance)/100).formatted(.currency(code:"EUR")):"—","Disponible après dépenses")
        case "Activité":return ("waveform.path.ecg",desk.feed.first?.label ?? "Aucun mouvement","Ouvrir le journal")
        case "Tâches":return ("checklist",ready ? p.todo ?? "À jour":"—","Prochaine tâche")
        case "Tables":return ("chair",ready ? "\(p.tables) tables":"—","\(p.seats) groupes placés")
        case "Album":return ("photo.stack",ready ? "\(p.photos) photos":"—","Ouvrir les souvenirs")
        case "Présents":return ("qrcode.viewfinder","\(desk.people.filter{$0.status == .accepted && $0.outside != true && $0.usedAt != nil}.reduce(0){$0+($1.admitted ?? $1.seats)}) / \(n)","Dans la salle")
        default:return ("envelope","\(waiting) en attente","Ouvrir les demandes")
        }
    }
}
