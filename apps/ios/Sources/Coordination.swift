import SwiftUI

struct TeamSpace:View {
    @Environment(Desk.self) private var desk
    let logout:()->Void
    var body:some View {
        NavigationStack {
            ScannerView().id(desk.activeID)
                .toolbar {
                    ToolbarItem(placement:.topBarLeading) { Button("Déconnexion",action:logout) }
                    ToolbarItem(placement:.topBarTrailing) {
                        if let e=desk.event {NavigationLink {Radio(event:e)} label:{Image(systemName:"waveform").accessibilityLabel("Radio")}}
                        if let e=desk.event,e.delegation=="editor" {
                            NavigationLink { Coordination(event:e).id(e.id) } label:{Image(systemName:"person.2.badge.gearshape").accessibilityLabel("Organisation")}
                        }
                    }
                }
        }.onAppear {desk.tab=3}
    }
}
struct CrewMember:Decodable,Identifiable {
    let id:UUID
    let email,duty:String
}

struct CrewView:View {
    @Environment(Desk.self) private var desk
    let event:Event
    @State private var members:[CrewMember]=[]
    @State private var email=""
    @State private var duty="scanner"
    @State private var message=""
    @State private var busy=false
    @State private var confirm=false
    var body:some View {
        Form {
            Section("Compte Eventy déjà confirmé") {
                TextField("Adresse e-mail",text:$email).textInputAutocapitalization(.never).keyboardType(.emailAddress).autocorrectionDisabled()
                Picker("Autorisation",selection:$duty) {
                    Text("Scanner").tag("scanner")
                    Text("Coorganisateur").tag("editor")
                }
                Text(duty=="scanner" ? "Contrôle des billets et sorties uniquement." : "Contrôle, préparation, budget, annonces et modération. Les coordonnées, repas et décisions restent privés.").font(.footnote)
                Button("Accorder l’accès") {confirm=true}.disabled(email.clean.isEmpty || busy || desk.demo)
            }
            if desk.demo { Text("Les droits d’équipe sont disponibles sur un événement réel.") }
            if !message.isEmpty {Text(message).foregroundStyle(.orange)}
            Section("Accès à cet événement") {
                ForEach(members) { member in
                    VStack(alignment:.leading) {
                        Text(member.email)
                        Text(member.duty=="editor" ? "Coorganisateur" : "Scanner").foregroundStyle(.secondary)
                        Button("Retirer l’accès",role:.destructive) {Task{await update(member.id.uuidString,"remove")}}.disabled(busy)
                    }
                }
            }
        }.navigationTitle("Équipe").task{await update("","read")}
        .confirmationDialog("Donner accès à "+event.name+" à "+email.clean+" ?",isPresented:$confirm,titleVisibility:.visible) {
            Button("Confirmer") {Task{await update(email.clean,duty)}}
        }
    }
    private func update(_ member:String,_ role:String) async {
        guard let client=desk.source as? Supabase,!busy else{return}
        busy=true;defer{busy=false}
        do {
            let data=try await client.rpc("crew",["p_event":event.id.uuidString,"p_member":member,"p_duty":role])
            members=try JSONDecoder().decode([CrewMember].self,from:data)
            email="";message=""
        } catch { message="Accès indisponible. Vérifiez l’adresse et la confirmation du compte." }
    }
}

struct Post:Codable,Identifiable {
    var id=UUID()
    var kind:String
    var body:String
    var amount=0
    var visible=false
    var done=false
    var yes=0
    var no=0
    var picture:String?
    var person:UUID?
    var author:String?
    static let titles=["quiz":"Quiz · Vrai ou faux","lost":"Objet perdu ou trouvé","challenge":"Défi photo","task":"Tâche","budget":"Budget prévu","income":"Participation","cost":"Dépense","table":"Table","seat":"Placement","news":"Annonce","gift":"Cadeau","poll":"Sondage","song":"Musique","ride":"Trajet","note":"Livre d’or","meal":"Repas","photo":"Photo","rating":"Avis sur 5","friend":"Entre amis","award":"Awards"]
    var label:String {Self.titles[kind] ?? kind}
    var image:UIImage? {
        guard let picture,let data=Data(base64Encoded:picture) else{return nil}
        return UIImage(data:data)
    }
}
struct EventBoard:Decodable {
    struct Gate:Decodable {let door:String;let total:Int}
    var line:LineState?
    var revision:String?
    var posts:[Post]=[]
    enum CodingKeys:String,CodingKey {case line,revision,posts,inside,doors,outside}
    init(){}
    init(from decoder:Decoder)throws {
        let c=try decoder.container(keyedBy:CodingKeys.self)
        line=try c.decodeIfPresent(LineState.self,forKey:.line)
        revision=try c.decodeIfPresent(String.self,forKey:.revision)
        posts=try c.decodeIfPresent([Post].self,forKey:.posts) ?? []
        inside=try c.decode(Int.self,forKey:.inside)
        doors=try c.decode([Gate].self,forKey:.doors)
        outside=try c.decode([UUID].self,forKey:.outside)
    }
    var inside=0
    var doors:[Gate]=[]
    var outside:[UUID]=[]
}
@MainActor @Observable final class Planning {
    var data=EventBoard()
    var busy=false
    var message=""
    var stamp=0
    func send(_ desk:Desk,_ event:Event,_ op:String="read",_ post:Post?=nil) async {
        if busy {return}
        if op != "read" {busy=true}
        stamp+=1
        let cycle=stamp
        defer{ if op != "read" {busy=false} }
        if desk.demo {
            if let post {
                switch op {
                case "add":
                    if post.kind=="seat" {data.posts.removeAll{$0.kind=="seat" && $0.person==post.person}}
                    data.posts.insert(post,at:0)
                case "move": if let i=data.posts.firstIndex(where:{$0.id==post.id}) {data.posts[i].amount=post.amount}
                case "delete": data.posts.removeAll{$0.id==post.id}
                case "done": if let i=data.posts.firstIndex(where:{$0.id==post.id}) {data.posts[i].done.toggle()}
                default:break
                }
            }
            data.inside=desk.people.filter{$0.usedAt != nil}.reduce(0){$0+$1.seats}
            return
        }
        guard let client=desk.source as? Supabase else{return}
        var payload:[String:Any]=["op":op]
        if let post {
            payload["kind"]=post.kind;payload["body"]=post.body
            payload["amount"]=post.amount;payload["id"]=post.id.uuidString
            payload["person"]=post.person?.uuidString
        }
        do {
            let value=try await client.rpc("plan_feed",["p_event":event.id.uuidString,"p_data":payload,"p_revision":data.revision ?? ""])
            guard cycle==stamp else{return}
            var next=try JSONDecoder().decode(EventBoard.self,from:value)
            if let revision=data.revision,revision==next.revision {next.posts=data.posts}
            data=next;message=""
        } catch {
            if cycle==stamp {message="Synchronisation impossible. Actualisez avant de continuer.";if event.delegation != nil {data=EventBoard()}}
        }
    }
}

struct Coordination:View {
    @Environment(Desk.self) private var desk
    @Environment(\.scenePhase) private var phase
    let event:Event
    @State private var plan=Planning()
    @State private var mode="Direct"
    @State private var text=""
    @State private var answer=true
    @State private var amount=""
    @State private var kind="task"

    @State private var screen=false
    @State private var release:Guest?
    @State private var query=""
    @State private var removing:Post?
    init(event:Event,initial:String="Direct") {
        self.event=event
        _mode=State(initialValue:initial)
        _kind=State(initialValue:initial=="Tables" ? "table":initial=="Direct" ? "news":initial=="Invités" ? "poll":"task")
    }
    private var owner:Bool {event.delegation==nil}
    private var people:[Guest] {desk.data.guests.filter{$0.eventId==event.id}}
    private var pages:[String] {owner ? ["Direct","Attente","Préparation","Tables","Invités","Équipe"] : ["Direct","Préparation","Invités"]}
    private var current:[String] {
        switch mode {
        case "Préparation": ["task","budget","cost","income"]
        case "Tables": ["table"]
        case "Direct": ["news"]
        default: ["poll","gift","song","award","challenge","quiz"]
        }
    }
    private var relevant:[Post] {
        plan.data.posts.filter{ mode=="Invités" ? ["poll","gift","song","challenge","quiz","lost","photo","note","ride","meal","rating","friend","award"].contains($0.kind) : current.contains($0.kind) && $0.kind != "table" }
    }
    var body:some View {
        List {
            Section {
                ScrollView(.horizontal,showsIndicators:false) {
                    HStack {ForEach(pages,id:\.self) { name in
                        Button(name){mode=name;kind=current[0];text="";amount=""}.buttonStyle(.bordered).tint(mode==name ? .ice : .secondary)
                    }}
                }
                if desk.demo {Text("Démo · Modifications temporaires").font(.caption)}
                if !plan.message.isEmpty {Text(plan.message).foregroundStyle(.orange)}
            }.listRowBackground(Color.clear).listRowInsets(EdgeInsets())
            if !desk.demo && (event.delegation==nil || event.delegation=="editor") {
                NavigationLink { EclipseDesk(event:event) } label: {Label("Régie Éclipse · plan et équipe",systemImage:"square.3.layers.3d")}
            }
            NavigationLink { AuraHub(event:event) } label: {Label("Espaces et passeports",systemImage:"sparkles.rectangle.stack")}
            if mode=="Équipe" {NavigationLink("Gérer les accès"){CrewView(event:event)}}
            else if mode=="Attente" { queue }
            else {
                if mode=="Direct" {live}
                if mode=="Préparation" {budget}
                compose
                if mode=="Tables" {seating}
                else { ForEach(relevant) { post in row(post) } }
            }
        }.navigationTitle(event.name).navigationBarTitleDisplayMode(.inline)
        .onChange(of:mode){kind=current[0]}
        .refreshable {await plan.send(desk,event)}
        .task(id:phase) {
            guard phase == .active else{return}
            while !Task.isCancelled {
                if !screen {await plan.send(desk,event)}
                do {try await Task.sleep(for:.seconds(20))} catch{return}
            }
        }
        .fullScreenCover(isPresented:$screen) {
            Wall(plan:plan,event:event).task(id:phase) {
                guard phase == .active else{return}
                while !Task.isCancelled {
                    await plan.send(desk,event)
                    do {try await Task.sleep(for:.seconds(8))} catch{return}
                }
            }
        }
        .confirmationDialog("Retirer cet élément ?",isPresented:Binding(get:{removing != nil},set:{if !$0{removing=nil}}),titleVisibility:.visible) {
            if let post=removing {Button("Retirer",role:.destructive){action("delete",post)}}
        }
        .confirmationDialog("Enregistrer la sortie du groupe et autoriser une nouvelle entrée ?",isPresented:Binding(get:{release != nil},set:{if !$0{release=nil}}),titleVisibility:.visible) {
            if let g=release { Button("Confirmer la sortie") {action("release",Post(kind:"exit",body:g.name,person:g.id))} }
        }
    }
    private func action(_ op:String,_ post:Post) {Task{await plan.send(desk,event,op,post)}}
    @ViewBuilder private var live:some View {
        if let line=plan.data.line,event.canScan { LiveTools(line:line,send:action).disabled(plan.busy || !plan.message.isEmpty) }
        Section("Sur place") {
            Text("\(plan.data.inside) personnes").font(.largeTitle.bold().monospacedDigit())
            ForEach(plan.data.doors,id:\.door) {g in LabeledContent(g.door,value:"\(g.total) passages")}
            Button("Mur en plein écran",systemImage:"tv") {screen=true}
            NavigationLink("Eventy Recap · Souvenirs") {Memories(event:event,plan:plan)}
            if owner && !desk.demo {
                DisclosureGroup("Sorties et retours") {
                    TextField("Chercher un invité entré",text:$query)
                    ForEach(people.filter{$0.usedAt != nil && $0.status == .accepted && (query.isEmpty || $0.name.localizedCaseInsensitiveContains(query))}) {g in
                        if plan.data.outside.contains(g.id){Text(g.name+" · Dehors")}
                        else {Button("Sortie · "+g.name){release=g}}
                    }
                }
            }
        }
    }
    @ViewBuilder private var queue:some View {
        let taken=people.filter{$0.status == .accepted}.reduce(0){$0+$1.seats}
        let left=max(0,(event.capacity ?? Int.max)-taken)
        let pending=people.filter{$0.status == .pending && !$0.absent}.sorted{$0.submittedAt<$1.submittedAt}
        let next=pending.first{$0.seats<=left}
        Section("Liste d’attente · \(pending.count)") {
            Text(event.capacity == nil ? "Capacité libre" : "\(left) places libres")
            Text("Le premier groupe qui tient dans la capacité restante est proposé. Confirmez dans la fiche pour émettre le billet.").font(.footnote)
            ForEach(pending) { g in
                NavigationLink {GuestView(id:g.id)} label:{
                    VStack(alignment:.leading){Text(g.name);Text("\(g.seats) place(s) · "+(g.id==next?.id ? "Proposé" : g.submittedAt.eventyTime)).foregroundStyle(g.id==next?.id ? Color.mint : Color.secondary)}
                }
            }
        }
    }
    private func sum(_ key:String)->Int {plan.data.posts.filter{$0.kind==key}.reduce(0){$0+$1.amount}}
    private func euros(_ n:Int)->String {(Double(n)/100).formatted(.currency(code:"EUR"))}
    private var budget:some View {
        Section("Budget") {
            let places=people.filter{$0.status == .accepted}.reduce(0){$0+$1.seats}
            if places>0 {
                LabeledContent("Prévu par personne",value:euros(sum("budget")/places))
                LabeledContent("Dépensé par personne",value:euros(sum("cost")/places))
                LabeledContent("Coût net par personne",value:euros((sum("cost")-sum("income"))/places))
            }
            LabeledContent("Enveloppe",value:euros(sum("budget")))
            LabeledContent("Dépenses",value:euros(sum("cost")))
            LabeledContent("Participations",value:euros(sum("income")))
            LabeledContent("Disponible",value:euros(sum("budget")+sum("income")-sum("cost")))
        }
    }
    private var compose:some View {
        Section("Ajouter") {
            if current.count>1 {Picker("Type",selection:$kind){ForEach(current,id:\.self){ Text(Post.titles[$0] ?? $0).tag($0) }}}
            TextField(Post.titles[kind] ?? "Texte",text:$text,axis:.vertical)
            let money=["budget","cost","income"].contains(kind)
            let value=Double(amount.replacingOccurrences(of:",",with:".")) ?? 0
            let valid=value>0 && value<1000000 && (value*100).rounded()<=99999999
            if money {TextField("Montant en €",text:$amount).keyboardType(.decimalPad)}
            if kind=="quiz" {
                Picker("Bonne réponse",selection:$answer) { Text("Vrai").tag(true);Text("Faux").tag(false) }.pickerStyle(.segmented)
            }
            let publish=["news","song","gift","poll","challenge","quiz","award"].contains(kind)
            Button(publish ? "Publier pour les invités" : "Ajouter") {
                let item=Post(kind:kind,body:text.clean,amount:kind=="quiz" ? (answer ? 1:2) : money && valid ? Int((value*100).rounded()) : 0,visible:publish)
                Task {
                    await plan.send(desk,event,"add",item)
                    if plan.message.isEmpty && text.clean==item.body {text="";amount=""}
                }
            }.disabled(plan.busy || text.clean.isEmpty || text.count>420 || (money && !valid))
        }
    }
    private func row(_ post:Post)->some View {
        VStack(alignment:.leading,spacing:9) {
            Text(post.label.uppercased()).font(.caption.bold()).foregroundStyle(Color.ice)
            if let image=post.image { Image(uiImage:image).resizable().scaledToFit().clipShape(RoundedRectangle(cornerRadius:14)) }
            if let name=post.author {Text(name).font(.headline)}
            Text(post.body).strikethrough(post.done)
            if post.kind=="quiz" { Text(post.amount==1 ? "Réponse · Vrai":"Réponse · Faux").font(.caption) }
            if ["budget","cost","income"].contains(post.kind) && post.amount>0 {Text(euros(post.amount)).monospacedDigit()}
            if ["poll","song","gift","award","quiz"].contains(post.kind) { Text(post.kind=="gift" ? (post.yes>0 ? "Réservé" : "Libre") : "\(post.yes) oui · \(post.no) non").font(.caption) }
            HStack {
                if !post.visible && ["song","ride","note","photo","friend","lost"].contains(post.kind) {
                    Button("Approuver"){action("approve",post)}
                }
                if post.kind=="task" {Button(post.done ? "Rouvrir" : "Terminer"){action("done",post)}}
                Spacer()
                Button("Retirer",role:.destructive){removing=post}
            }.buttonStyle(.borderless).disabled(plan.busy)
        }
    }
    @ViewBuilder private var seating:some View {
        let tables=plan.data.posts.filter{$0.kind=="table"}
        let seats=plan.data.posts.filter{$0.kind=="seat"}
        if !tables.isEmpty {
            Seating(tables:Array(tables.reversed()),seats:seats,people:people,send:action).disabled(plan.busy)
        }
        Section("Glissez un nom sur une table ou utilisez son menu") {
            ForEach(tables) { t in
                VStack(alignment:.leading) {
                    Text(t.body).font(.headline)
                    ForEach(seats.filter{$0.body==t.body}) { seat in
                        Text(seat.author ?? people.first(where:{$0.id==seat.person})?.name ?? "Invité").draggable(seat.person?.uuidString ?? "")
                    }
                }.frame(maxWidth:.infinity,minHeight:65,alignment:.leading).padding(10).panel()
                .dropDestination(for:String.self) { ids,_ in
                    guard let id=ids.first,let g=people.first(where:{$0.status == .accepted && $0.id.uuidString==id}) else{return false}
                    action("add",Post(kind:"seat",body:t.body,person:g.id));return true
                }
                .swipeActions {if !seats.contains(where:{$0.body==t.body}){Button("Supprimer",role:.destructive){removing=t}}}
            }
            ForEach(people.filter{$0.status == .accepted}) {g in
                let seat=seats.first{$0.person==g.id}
                Menu {
                    ForEach(tables){t in Button(t.body){action("add",Post(kind:"seat",body:t.body,person:g.id))}}
                    if let seat {Button("Retirer le placement",role:.destructive){action("delete",seat)}}
                } label:{ LabeledContent(g.name+" · \(g.seats)",value:seat?.body ?? "À placer") }.draggable(g.id.uuidString)
            }
        }
    }
}

struct Wall:View {
    let plan:Planning
    let event:Event
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var index=0
    var body:some View {
        let photos=plan.data.posts.filter{$0.kind=="photo" && $0.visible}
        ZStack {
            Landscape(event:event,live:false).ignoresSafeArea()
            if !photos.isEmpty,let image=photos[index%photos.count].image {
                Image(uiImage:image).resizable().scaledToFit().id(photos[index%photos.count].id).transition(.opacity)
            }
            VStack {
                HStack {Text(event.name).font(.title.bold());Spacer();Button("Fermer"){dismiss()}}.padding().background(.ultraThinMaterial)
                Spacer()
                if !plan.message.isEmpty { Text("Actualisation interrompue").padding().background(.black.opacity(0.75),in:Capsule()) }
                if let news=plan.data.posts.first(where:{$0.kind=="news"}) {
                    Text(news.body).font(.title2.bold()).padding().background(.black.opacity(0.65),in:RoundedRectangle(cornerRadius:20))
                }
                Text("\(plan.data.inside) sur place").font(.largeTitle.bold().monospacedDigit()).padding().background(.black.opacity(0.7),in:Capsule()).padding()
            }
        }.task(id:reduced){
            guard !reduced else{return}
            while !Task.isCancelled {
                do{try await Task.sleep(for:.seconds(6))}catch{return}
                withAnimation(.easeInOut(duration:0.35)){index+=1}
            }
        }.onTapGesture{index+=1}
    }
}
