import SwiftUI

private struct ContactCard:Codable,Identifiable {
    let first,last,phone:String
    var agreement:Date?
    var group:String?
    var id:String {phone}
}
struct AuraDirectory:View {
    @Environment(Desk.self) private var desk
    @Environment(\.scenePhase) private var phase
    @Environment(\.dismiss) private var dismiss
    var candidate:Guest?
    var choose:((String,String,String)->Void)?
    @State private var cards:[ContactCard]=[]
    @State private var allowed=false
    @State private var consent=false
    @State private var status=""
    @State private var search=""
    var body:some View {
        List {
            if allowed {
                if let g=candidate {
                    Section(g.name) {
                        Toggle("Cette personne accepte d’être conservée pour d’autres invitations.",isOn:$consent)
                        Button("Mémoriser les coordonnées"){
                            save([ContactCard(first:g.firstName,last:g.lastName,phone:g.phone,agreement:Date.now,group:g.badge)]+cards.filter{$0.id != g.phone})
                            consent=false
                        }.disabled(!consent || !g.validPhone)
                    }
                }
                Section("Sur cet appareil · hors nettoyage de l’événement") {
                    TextField("Rechercher",text:$search)
                    ForEach(cards.filter{search.isEmpty || ($0.first+" "+$0.last).localizedCaseInsensitiveContains(search)}){c in
                        VStack(alignment:.leading){
                            Text(c.first+" "+c.last).bold()
                            Text(c.phone).font(.caption)
                            if let stamp=c.agreement {Text("Accord noté le "+stamp.eventyTime).font(.caption2)}
                            let past=desk.data.guests.filter{$0.phone==c.phone && $0.usedAt != nil}
                            Text((c.group ?? "")+" · "+String(past.count)+" présence(s)").font(.caption)
                            DisclosureGroup("Historique"){
                                ForEach(past){g in
                                    if let e=desk.data.events.first(where:{$0.id==g.eventId}){Text(e.name+" · "+e.ticketDates).font(.caption)}
                                }
                            }
                            if let choose {Button("Utiliser ces coordonnées"){choose(c.first,c.last,c.phone);dismiss()}}
                        }.swipeActions {Button("Oublier",role:.destructive){save(cards.filter{$0.id != c.id})}}
                    }
                    Text("Balayez une ligne pour oublier le contact, notamment en cas de retrait de l’accord.").font(.footnote)
                }
            } else {
                Button("Déverrouiller le répertoire",systemImage:"lock"){Task{await open()}}
            }
            if !status.isEmpty {Text(status)}
        }.navigationTitle("Répertoire").privacySensitive().onChange(of:phase) {
            if phase == .background {allowed=false;cards=[];consent=false;search="";status=""}
        }
    }
    private func open()async {
        guard await DeviceLock.verify(),phase != .background,let key=(desk.source as? Supabase)?.addressBook else{status="Accès indisponible.";return}
        do {
            if let text=Vault.read(key){cards=try JSONDecoder().decode([ContactCard].self,from:Data(text.utf8))}
            allowed=true;status=""
        } catch {status="Répertoire illisible."}
    }
    private func save(_ next:[ContactCard]) {
        guard allowed,let key=(desk.source as? Supabase)?.addressBook else{return}
        do {
            try Vault.store(String(decoding:JSONEncoder().encode(next),as:UTF8.self),key)
            cards=next;status="Répertoire mis à jour."
        } catch {status="Enregistrement impossible."}
    }
}
