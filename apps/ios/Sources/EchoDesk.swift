import SwiftUI

struct EchoQueue:Decodable {
    struct Offer:Decodable {let guest:UUID;let until:Double}
    struct Request:Decodable,Identifiable {let id,sender,recipient:UUID;let expires:Double}
    var offer:Offer?
    var requests=[Request]()
}
struct EchoDecisions:View {
    @Environment(Desk.self) private var desk
    @Environment(\.scenePhase) private var phase
    let event:Event
    @State private var choices=EchoQueue()
    @State private var selected:EchoQueue.Request?
    @State private var error=""
    @State private var reading=false
    private func guest(_ id:UUID)->Guest? {desk.people.first{$0.id==id}}
    var body:some View {
        List {
            if !error.isEmpty {Text(error).foregroundStyle(.orange)}
            Section("Priorité du moment") {
                if let slot=choices.offer, let g=guest(slot.guest),g.status == .pending {
                    NavigationLink(g.name){GuestView(id:g.id)}
                    Text("Jusqu’à "+Date(timeIntervalSince1970:slot.until).formatted(date:.omitted,time:.shortened))
                } else {
                    Text(event.echo.queue == true ? "Aucun groupe éligible." : "Activez la priorité tournante dans le studio Écho.")
                }
                NavigationLink("Toutes les demandes"){Coordination(event:event,initial:"Attente")}
            }
            Section("Transferts à valider") {
                if choices.requests.isEmpty {Text("Aucune cession en attente.")}
                ForEach(choices.requests){r in
                    VStack(alignment:.leading,spacing:9) {
                        Text((guest(r.sender)?.name ?? "Titulaire")+" → "+(guest(r.recipient)?.name ?? "Destinataire")).font(.headline)
                        Text("Expire le "+Date(timeIntervalSince1970:r.expires).eventyTime).font(.caption)
                        HStack{
                            Button("Approuver"){selected=r}
                            Button("Refuser",role:.destructive){Task{await decide(r,accept:false)}}
                        }.buttonStyle(.bordered).disabled(desk.busy || guest(r.recipient)==nil || guest(r.sender)==nil)
                    }
                }
            }
        }.navigationTitle("File et transferts").refreshable{await load()}
        .task(id:phase){
            guard phase == .active else{return}
            while !Task.isCancelled {
                await load()
                do {try await Task.sleep(for:.seconds(30))}catch{return}
            }
        }
        .confirmationDialog("Invalider le billet initial et créer un billet pour le destinataire ?",isPresented:Binding(get:{selected != nil},set:{if !$0 {selected=nil}}),titleVisibility:.visible,presenting:selected){r in
            Button("Transférer",role:.destructive){Task{await decide(r,accept:true)}}
        } message:{_ in Text("Le nouveau billet sera accessible dans la fiche du destinataire. Aucun SMS automatique.")}
    }
    private func load()async {
        guard !reading,let client=desk.source as? Supabase else{return}
        reading=true;defer{reading=false}
        do {
            let raw=try await client.rpc("echo_manage",["p_event":event.id.uuidString,"p_action":"read","p_id":NSNull()])
            choices=try JSONDecoder().decode(EchoQueue.self,from:raw)
            error=""
        }catch{self.error="Actualisation impossible. Vérifiez la connexion."}
    }
    private func decide(_ r:EchoQueue.Request,accept:Bool)async {
        guard let client=desk.source as? Supabase else{return}
        let old=guest(r.sender)?.ticketId
        _=await desk.change { try await client.handoff(event.id,r.id,accept:accept,old:old) }
        await load()
    }
}

struct EchoSeries:View {
    @Environment(Desk.self) private var desk
    let event:Event
    @State private var monthly=false
    @State private var count=3
    @State private var created=0
    @State private var confirm=false
    @State private var started=false
    private func occurrence(_ index:Int)->Event {
        var c=Calendar(identifier:.gregorian)
        c.timeZone=TimeZone(identifier:"Europe/Paris") ?? .current
        var item=event.draftCopy()
        item.name=event.name
        item.startsAt=c.date(byAdding:monthly ? .month : .weekOfYear,value:index,to:event.startsAt) ?? event.startsAt
        item.endsAt=item.startsAt.addingTimeInterval(event.endsAt.timeIntervalSince(event.startsAt))
        return item
    }
    var body:some View {
        Form {
            Section("Récurrence · heure de Paris") {
                Picker("Rythme",selection:$monthly){Text("Semaine").tag(false);Text("Mois").tag(true)}.pickerStyle(.segmented)
                Stepper("\(count) occurrences",value:$count,in:1...12)
            }.disabled(started)
            Section("Brouillons indépendants") {
                ForEach(1...count,id:\.self){n in
                    Label(occurrence(n).ticketDates,systemImage:n<=created ? "checkmark.circle.fill":"calendar")
                }
                Text("La mise en page et les questions sont reprises. Les invités et leurs billets restent sur l’événement initial.").font(.caption)
                Button("Créer les brouillons"){confirm=true}.disabled(desk.busy || started)
                if started {Text("\(created) sur \(count) créés. Vérifiez les événements avant de relancer une série.")}
            }
        }.navigationTitle("Créer une série")
        .confirmationDialog("Créer \(count) événements non publiés ?",isPresented:$confirm,titleVisibility:.visible){
            Button("Créer"){Task{
                started=true
                _=await desk.change {
                    for index in 1...count {
                        _=try await desk.source.save(occurrence(index),new:true)
                        created=index
                    }
                }
                if created<count {await desk.refresh()}
            }}
        }
    }
}

struct EchoServices:View {
    @Environment(Desk.self) private var desk
    @AppStorage("portal") private var portal=Supabase.portalURL
    @State private var usage=""
    @State private var sql=""
    var body:some View {
        List {
            Section("Synchronisation") {
                Text(portal).textSelection(.enabled)
                LabeledContent("Données",value:desk.stale ? "À actualiser":"Dernier état reçu")
                if let stamp=desk.synced {LabeledContent("Synchronisation",value:stamp.eventyTime)}
                LabeledContent("Flux en direct",value:desk.live ? "Connecté":"Inactif")
                Button("Actualiser"){Task{await desk.refresh()}}
            }
            Section("Cloudflare · relevé manuel du jour") {
                Link("Ouvrir les statistiques Cloudflare",destination:URL(string:"https://dash.cloudflare.com/")!)
                Text("Recopiez les compteurs du tableau de bord. Eventy ne détient pas de clé d’administration. Les estimations restent sur cet écran.").font(.caption)
                meter("Workers · requêtes",value:$usage)
                meter("Hyperdrive · requêtes SQL",value:$sql)
            }
            Section("Confidentialité · rappels à 30 jours") {
                if !desk.demo {NavigationLink("Accords et contacts mémorisés"){AuraDirectory()}}
                ForEach(desk.data.events.filter{$0.delegation==nil}){e in
                    VStack(alignment:.leading){
                        Text(e.name)
                        Text(e.cleanupAt.eventyTime).foregroundStyle(e.cleanupAt <= .now ? Color.orange : Color.secondary)
                    }
                }
                Text("L’échéance est un rappel. L’effacement des fiches reste manuel. Les contacts et les dépenses locales s’effacent séparément.").font(.footnote)
            }
        }.navigationTitle("Services et données")
    }
    @ViewBuilder func meter(_ name:String,value:Binding<String>)->some View {
        TextField(name,text:value).keyboardType(.numberPad)
        if let n=Int(value.wrappedValue),n>=0 {
            ProgressView(value:min(1,Double(n)/100000)).tint(n>=80000 ? .orange:.green)
            Text("\(max(0,100000-n)) sur 100 000 disponibles selon ce relevé").font(.caption)
        }
    }
}

struct EchoRehearsal:View {
    let event:Event
    @State private var records=[String:Date]()
    @State private var verdict="Choisissez un passage fictif."
    @State private var valid=false
    var body:some View {
        List {
            Section("Répétition · données fictives"){
                AdmissionPass(event:event,name:"Jade Roy",seats:1,token:nil,still:true)
                Label(verdict,systemImage:valid ? "checkmark.seal":"viewfinder").foregroundStyle(valid ? LensPalette.lime:LensPalette.champagne)
                Text("\(records.count) entrées · aucune écriture en production").font(.caption)
            }
            Section("Simuler un contrôle") {
                ForEach(["Jade Roy","Camille Martin","Mauvaise porte","QR inconnu"],id:\.self){item in
                    Button(item){
                        valid=false
                        if item=="Mauvaise porte" {verdict=Entry.label("zone")}
                        else if item=="QR inconnu" {verdict=Entry.label("invalid")}
                        else if let date=records[item] {verdict="Déjà utilisé · "+date.formatted(date:.omitted,time:.standard)}
                        else {records[item]=Date.now;valid=true;verdict="Accès autorisé · "+item}
                    }
                }
                Button("Recommencer"){records.removeAll();valid=false;verdict="Prêt"}
            }
        }.navigationTitle("Répétition")
    }
}
