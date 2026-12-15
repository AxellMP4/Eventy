import SwiftUI

struct LineState:Decodable {
    var opened:Bool
    var waiting:Int
    var first:UUID?
    var flash:Double?
}

struct LiveTools:View {
    let line:LineState
    let send:(String,Post)->Void
    @State private var confirm=false
    var body:some View {
        Section("File virtuelle · \(line.waiting) groupe(s)") {
            Button(line.opened ? "Suspendre les inscriptions" : "Ouvrir la file") {
                send(line.opened ? "stop_line":"start_line",Post(kind:"line",body:""))
            }
            if let id=line.first {
                Button("Appeler le groupe suivant",systemImage:"bell") {
                    send("call",Post(id:id,kind:"line",body:""))
                }
            }
            Text("L’appel s’affiche sur le billet ouvert. L’entrée reste à scanner. Suspendre garde la file existante.").font(.caption)
        }
        Section("Eventy Flash") {
            TimelineView(.periodic(from:.now,by:1)) { t in
                let remaining=Int(ceil((line.flash ?? 0)-t.date.timeIntervalSince1970))
                Button(remaining>0 ? "Départ dans \(remaining) s" : remaining > -12 ? "Vague en cours" : "Préparer une vague lumineuse",systemImage:"sun.max") {confirm=true}
                    .disabled(remaining > -12)
            }
            Text("Les participants volontaires doivent garder leur billet ouvert. La synchronisation dépend du réseau.").font(.caption)
        }.confirmationDialog("Lancer dans 18 secondes sur les écrans volontaires ?",isPresented:$confirm,titleVisibility:.visible) {
            Button("Programmer la vague"){send("flash",Post(kind:"flash",body:""))}
        }
    }
}

enum Occasion:String,CaseIterable {
    case birthday="Anniversaire", wedding="Mariage", festival="Festival", party="Soirée privée"
    func apply(to event:inout Event) {
        let config:(art:Int,style:Int,theme:Int,size:Int,intro:String,question:String,stages:[String],zones:String)
        switch self {
        case .birthday: config=(7,4,5,30,"On souffle les bougies ensemble ?","Une chanson pour la soirée ?",["Accueil","Gâteau","Danse"],"Salon @32,50\nBuffet @75,30")
        case .wedding: config=(2,6,3,100,"Nous avons hâte de célébrer ce jour avec vous.","Avez-vous des restrictions alimentaires ?",["Cérémonie","Vin d’honneur","Dîner"],"Cérémonie @25,30\nDîner @68,62")
        case .festival: config=(39,2,4,500,"Retrouvez-nous devant la scène.","Quel artiste attendez-vous ?",["Ouverture","Premier live","Tête d’affiche"],"Entrée @20,75\nScène @45,20\nVillage @78,55")
        case .party: config=(13,1,0,50,"Votre invitation personnelle pour une soirée entre amis.","Un titre pour le DJ ?",["Accueil","Cocktail","DJ set"],"Vestiaire @20,65\nPiste @52,34\nBar @80,62")
        }
        if event.name.clean.isEmpty {event.name=rawValue}
        event.art=config.art;event.cover="";event.hue=0;event.motion=1
        event.ticketStyle=config.style;event.ticketArt=config.art;event.ticketTilt=2;event.ticketFoil=true
        event.capacity=config.size;event.rsvp=true;event.maxExtra=1;event.intro=config.intro;event.question=config.question
        var look=Identity()
        look.theme=Identity.themes[config.theme];look.accent=Identity.colors[config.theme]
        look.material=self == .wedding ? "Gold Edition":"Pearl"
        event.invitationFx=true
        look.pulse=Composition(opening:self == .festival ? "Rideau":"Enveloppe",sparks:true,zones:config.zones,thanks:"Merci d’avoir partagé ce moment avec nous.")
        event.look=look
        let formatter=DateFormatter()
        formatter.timeZone=TimeZone(identifier:"Europe/Paris");formatter.dateFormat="HH:mm"
        event.program=config.stages.enumerated().map { index,stage in formatter.string(from:event.startsAt.addingTimeInterval(Double(index)*3600))+" · "+stage }.joined(separator:"\n")
    }
}

struct GateDirectory:View {
    @Environment(Desk.self) private var desk
    @Environment(\.dismiss) private var dismiss
    @State private var query=""
    let id:UUID
    var body:some View {
        NavigationStack {
            List {
                ForEach(desk.people.filter{$0.eventId == id && $0.name.localizedStandardContains(query.clean) && !query.clean.isEmpty}) { g in
                    NavigationLink { GuestView(id:g.id) } label:{
                        VStack(alignment:.leading) {
                            Text(g.name).font(.headline)
                            Text(g.statusLabel+" · \(g.remaining) place(s) restante(s)").font(.caption)
                        }
                    }
                }
            }.searchable(text:$query,prompt:"Nom ou prénom · dictée du clavier")
             .overlay {if query.clean.isEmpty {ContentUnavailableView("Rechercher un invité",systemImage:"person.text.rectangle",description:Text("Le contrôle de l’entrée nécessite toujours le billet."))}}
             .navigationTitle("Accueil manuel").navigationBarTitleDisplayMode(.inline)
             .toolbar{Button("Fermer"){dismiss()}}
        }
    }
}
