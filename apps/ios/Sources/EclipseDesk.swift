import SwiftUI

struct DetachTicket:View {
    @Environment(Desk.self) private var desk
    @Environment(\.dismiss) private var dismiss
    let group:Guest
    @State private var first=""
    @State private var last=""
    @State private var phone=""
    @State private var confirm=false
    var body:some View {
        Form {
            Section("Accompagnant") {
                TextField("Prénom",text:$first).textContentType(.givenName)
                TextField("Nom",text:$last).textContentType(.familyName)
                TextField("Téléphone distinct",text:$phone).keyboardType(.phonePad)
            }
            Text("Le billet de \(group.name) passera de \(group.seats) à \(group.seats-1) place(s). L’accompagnant aura sa propre fiche et un QR indépendant. Aucun SMS automatique.")
            Button("Créer le billet"){confirm=true}
                .disabled(desk.busy || first.clean.isEmpty || last.clean.isEmpty || max(first.count,last.count)>64 || phone.normalizedPhone.range(of:"^[+][1-9][0-9]{7,14}$",options:.regularExpression)==nil)
        }.navigationTitle("Séparer une place")
        .confirmationDialog("Retirer une place du groupe et la réattribuer ?",isPresented:$confirm) {
            Button("Confirmer"){Task {
                guard let api=desk.source as? Supabase else{return}
                if await desk.change({try await api.detach(group,first:first,last:last,phone:phone)}) {dismiss()}
            }}
        }
    }
}

struct EclipseEntry:Decodable,Identifiable {
    let id:UUID
    let kind,body:String
    let quantity,total:Int
    let approved,done:Bool
    let code:String?
    let starts,ends:Double?
    let x,y:Double
    var title:String {eclipseNames[kind] ?? kind}
    var symbol:String {
        switch kind {
        case "table":"table.furniture"
        case "bar":"wineglass"
        case "door":"door.left.hand.open"
        case "stage":"music.mic"
        default:"mappin.circle.fill"
        }
    }
}
private let eclipseNames=["table":"Table","stage":"Scène","door":"Porte","bar":"Bar","zone":"Étape QR","shift":"Relève","break":"Pause","stock":"Stock","gift":"Cadeau","song":"Karaoké","cue":"Annonce sur place","highlight":"Moment à retenir","winner":"Tirage"]
private let layouts=["table","stage","door","bar","zone"]
private let tabs=[layouts,["shift","break","stock"],["gift","cue","highlight","song","winner"]]
private struct FloorMarker:View {
    let entry:EclipseEntry
    let size:CGSize
    let save:(Double,Double)->Void
    @GestureState private var delta=CGSize.zero
    private func point(_ offset:CGSize)->CGPoint {
        let w=max(1,size.width-88),h=max(1,size.height-64)
        return CGPoint(x:44+min(w,max(0,entry.x*w+offset.width)),y:32+min(h,max(0,entry.y*h+offset.height)))
    }
    var body:some View {
        VStack(spacing:3){
            Image(systemName:entry.symbol)
            Text(entry.body).lineLimit(1)
            if entry.kind=="zone" {Text("\(entry.total) visa(s)").monospacedDigit()}
        }.font(.caption2.bold()).frame(width:82,height:58)
         .foregroundStyle(.white).background(.indigo.opacity(0.82),in:RoundedRectangle(cornerRadius:14))
         .position(point(delta))
         .gesture(DragGesture().updating($delta){v,s,_ in s=v.translation}.onEnded{v in
             let p=point(v.translation)
             save((p.x-44)/max(1,size.width-88),(p.y-32)/max(1,size.height-64))
         })
    }
}

struct EclipseDesk:View {
    @Environment(Desk.self) private var desk
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduced
    let event:Event
    @State private var rows:[EclipseEntry]=[]
    @State private var page=0
    @State private var kind="table"
    @State private var title=""
    @State private var qty=1
    @State private var start=Date.now
    @State private var end=Date.now.addingTimeInterval(3600)
    @State private var busy=false
    @State private var note=""
    @State private var removing:EclipseEntry?
    @State private var drawing=false
    private var schedule:Bool {kind=="shift" || kind=="break"}
    private var stock:Bool {kind=="stock" || kind=="table" || kind=="zone"}
    private var visible:[EclipseEntry] { rows.filter{tabs[page].contains($0.kind)} }
    var body:some View {
        List {
            Section {
                Picker("Vue",selection:$page){
                    Text("Plan").tag(0);Text("Équipe").tag(1);Text("Direct").tag(2)
                }.pickerStyle(.segmented).onChange(of:page){kind=tabs[page][0];title="";qty=1}
                if !note.isEmpty {Text(note).foregroundStyle(.orange)}
                if page==0 {floor}
                if page==2 {
                    NavigationLink("Radio et écrans"){PulseControl(event:event)}
                    if event.delegation==nil {
                        Button("Tirer au sort parmi les billets présents"){drawing=true}
                            .confirmationDialog("Un gagnant par billet présent, sans répétition.",isPresented:$drawing){
                                Button("Lancer le tirage"){act("raffle")}
                            }
                    }
                }
            }
            Section("Ajouter") {composer}
            Section("Sur place") {
                if visible.isEmpty {Text("Aucun élément pour le moment.").foregroundStyle(.secondary)}
                ForEach(visible) { entry in row(entry) }
            }
        }.navigationTitle("Régie Éclipse").navigationBarTitleDisplayMode(.inline)
        .refreshable {await run(["op":"read"])}
        .task(id:phase) {
            guard phase == .active else{return}
            while !Task.isCancelled {
                await run(["op":"read"])
                do{try await Task.sleep(for:.seconds(25))}catch{return}
            }
        }
        .confirmationDialog("Retirer cet élément et ses réservations ou visas ?",isPresented:Binding(get:{removing != nil},set:{if !$0{removing=nil}}),presenting:removing){entry in
            Button("Retirer",role:.destructive){act("remove",entry)}
        }
    }
    @ViewBuilder private var floor:some View {
        GeometryReader { geo in
            ZStack{
                RoundedRectangle(cornerRadius:20).fill(.indigo.opacity(0.13))
                Canvas {ctx,size in
                    for y in stride(from:12.0,to:size.height,by:20) {
                        for x in stride(from:12.0,to:size.width,by:20) {
                            ctx.fill(Path(ellipseIn:CGRect(x:x,y:y,width:2,height:2)),with:.color(.secondary.opacity(0.35)))
                        }
                    }
                }
                ForEach(visible){entry in
                    FloorMarker(entry:entry,size:geo.size){x,y in act("move",entry,["x":x,"y":y])}
                }
            }
        }.frame(height:300).disabled(busy)
        Text("Faites glisser les éléments. Les compteurs QR indiquent la dernière étape pointée volontairement par chaque billet.").font(.caption).foregroundStyle(.secondary)
    }
    @ViewBuilder private var composer:some View {
        Picker("Type",selection:$kind){
            ForEach(tabs[page].filter{!["song","winner"].contains($0)},id:\.self){k in Text(eclipseNames[k] ?? k).tag(k)}
        }
        TextField(schedule ? "Personne et poste":"Intitulé ou message",text:$title,axis:.vertical)
        if schedule {
            DatePicker("Début",selection:$start)
            DatePicker("Fin",selection:$end)
        }
        if stock {Stepper((kind=="stock" ? "Quantité":"Capacité")+" · \(qty)",value:$qty,in:1...9999)}
        if kind=="cue" {Text("Brouillon privé. Diffusez ensuite aux billets déjà entrés.").font(.caption)}
        if kind=="highlight" || kind=="gift" {Text("Visible sur les billets actifs dès l’ajout.").font(.caption)}
        Button("Ajouter"){
            var data:[String:Any]=["op":"add","kind":kind,"body":title.clean,"quantity":stock ? qty:1]
            if schedule {data["starts"]=start.timeIntervalSince1970;data["ends"]=end.timeIntervalSince1970}
            Task{await run(data)}
        }.disabled(busy || title.clean.isEmpty || title.count>160 || (schedule && end<=start))
    }
    @ViewBuilder private func row(_ e:EclipseEntry)->some View {
        VStack(alignment:.leading,spacing:9) {
            HStack {
                Text(e.title).font(.caption.bold()).foregroundStyle(Color.ice)
                Spacer()
                Button("Retirer",systemImage:"trash",role:.destructive){removing=e}.labelStyle(.iconOnly)
            }
            Text(e.body).font(.headline).strikethrough(e.done).textSelection(.enabled)
            if let a=e.starts,let b=e.ends {
                Text(Date(timeIntervalSince1970:a).formatted()+" – "+Date(timeIntervalSince1970:b).formatted()).font(.caption)
            }
            if e.kind=="stock" {
                HStack{
                    Button("−"){act("stock",e,["delta":-1])}.disabled(e.quantity==0)
                    Text("\(e.quantity)").monospacedDigit().contentTransition(.numericText())
                    Button("+"){act("stock",e,["delta":1])}.disabled(e.quantity>=9999)
                    if e.quantity==0 {Text("À réapprovisionner").foregroundStyle(.orange)}
                }
            }
            if e.kind=="table" {Text("\(e.quantity) place(s)")}
            if e.kind=="gift" {Text(e.total==0 ? "Disponible":"Réservé")}
            if let code=e.code {
                Text("\(e.total) / \(e.quantity) · Derniers visas").foregroundStyle(e.total>=e.quantity ? Color.orange:.secondary)
                DisclosureGroup("Afficher le point de passage"){
                    QR(value:code,margin:15).frame(height:180)
                    Text(code).font(.caption.monospaced()).textSelection(.enabled)
                    ShareLink(item:code)
                }
            }
            if ["shift","break","song","stock"].contains(e.kind) {
                Button(e.done ? "Rouvrir":(e.kind=="shift" ? "Confirmer la relève":"Terminer")){act("done",e)}
            }
            if ["cue","song"].contains(e.kind){
                Button(e.approved ? "Masquer":(e.kind=="song" ? "Accepter le morceau":"Diffuser sur place")){act("show",e)}
            }
        }.buttonStyle(.borderless).disabled(busy)
    }
    private func act(_ op:String,_ entry:EclipseEntry?=nil,_ extra:[String:Any]=[:]){
        var data=extra;data["op"]=op;data["id"]=entry?.id.uuidString
        Task{await run(data)}
    }
    private func run(_ data:[String:Any]) async {
        guard !busy,let api=desk.source as? Supabase else{return}
        busy=true;defer{busy=false}
        do {
            let updated=try await api.eclipse(event.id,data)
            if !Task.isCancelled {
                withAnimation(reduced ? nil:.smooth){rows=updated}
                note=""
                if data["op"] as? String=="add" {title=""}
            }
        } catch {if !Task.isCancelled {note="Action indisponible. Vérifiez la connexion, les droits et les billets éligibles."}}
    }
}
