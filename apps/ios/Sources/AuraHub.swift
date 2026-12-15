import SwiftUI
import AVKit

private struct AuraItem: Decodable, Identifiable {
    let id: UUID
    let kind,body:String
    let approved,done:Bool
    let capacity,total:Int?
    let starts:Double?
    let format,media:String?
    let person:UUID?
}
private struct AuraResult:Decodable {let items:[AuraItem]}
private let auraLabels = ["room":"Salle","trip":"Navette","menu":"Menu","crew":"Mission","secret":"Lieu secret","countdown":"Décompte","rule":"Annonce automatique","capsule":"Capsule","reply":"Réponse privée","stamp":"Visa","booking":"Réservation","moment":"Moment","match":"Rencontres","wall":"Livre d’or","message":"Message privé"]

struct AuraHub:View {
    @Environment(Desk.self) private var desk
    let event:Event
    @State private var items:[AuraItem]=[]
    @State private var kind="room"
    @State private var topic=""
    @State private var time=Date.now.addingTimeInterval(3600)
    @State private var capacity=""
    @State private var recipient:UUID?
    @State private var removing:AuraItem?
    @State private var preview:AuraItem?
    @State private var busy=false
    @State private var note=""
    @State private var filter="Tous"
    private var owner:Bool {event.delegation==nil}
    private var options:[String] {["room","trip","menu","crew","secret","countdown","rule","capsule"]+(owner ? ["stamp","reply"]:[])}
    private var people:[Guest] {desk.data.guests.filter{$0.eventId==event.id && $0.status == .accepted}}
    private var scheduled:Bool {["trip","crew","secret","countdown","capsule"].contains(kind)}
    private var limited:Bool {["room","trip","menu","rule"].contains(kind)}
    private var personal:Bool {["stamp","reply"].contains(kind)}
    private var invalid:Bool {
        if busy || desk.demo || topic.clean.isEmpty || topic.count>420 {return true}
        if personal && recipient==nil {return true}
        if limited && (!capacity.isEmpty || kind=="rule") && !(1...20000).contains(Int(capacity) ?? 0){return true}
        return ["secret","countdown","capsule","trip"].contains(kind) && time <= .now
    }
    private var filtered:[AuraItem] {
        items.filter{x in
            switch filter {
            case "Modération":return !x.approved && x.kind != "message"
            case "Équipe":return ["crew","rule","countdown","secret"].contains(x.kind)
            case "Privé":return ["reply","message","stamp"].contains(x.kind)
            case "Réservations":return ["booking","room","menu","trip"].contains(x.kind)
            default:return true
            }
        }
    }
    var body:some View {
        List {
            Section {
                Label(event.name,systemImage:"sparkles").font(.title2.bold())
                Text("Les réservations, annonces et souvenirs sont accessibles depuis le billet personnel.").font(.subheadline)
                if desk.demo {Text("Les échanges privés nécessitent un événement publié.")}
                if !note.isEmpty {Text(note).foregroundStyle(.orange)}
            }.listRowBackground(LinearGradient(colors:[.indigo.opacity(0.35),.purple.opacity(0.14)],startPoint:.topLeading,endPoint:.bottomTrailing))
            Section("Créer") {
                Picker("Type",selection:$kind){ForEach(options,id:\.self){k in Text(auraLabels[k] ?? k).tag(k)}}
                if personal {
                    Picker("Destinataire",selection:$recipient) {
                        Text("Choisir").tag(nil as UUID?)
                        ForEach(people){g in Text(g.name).tag(Optional(g.id))}
                    }
                }
                TextField(kind=="crew" ? "Responsable et mission" : kind=="menu" ? "Menu et allergènes":"Texte ou intitulé",text:$topic,axis:.vertical)
                if scheduled {DatePicker(kind=="trip" ? "Départ":kind=="crew" ? "Échéance":"Ouverture",selection:$time)}
                if limited {TextField(kind=="rule" ? "Seuil de présence":"Places (facultatif)",text:$capacity).keyboardType(.numberPad)}
                if kind=="rule" {Text("L’annonce apparaît sur les billets tant que le nombre de personnes présentes atteint le seuil.").font(.footnote)}
                if kind=="secret" {Text("Utilisez un lieu provisoire dans la fiche publique. Seul ce message sera masqué jusqu’à l’ouverture.").font(.footnote)}
                if kind=="capsule" {Text("Ouverture avant la fin de l’événement + 30 jours.").font(.footnote)}
                Button("Enregistrer"){Task{await update("add")}}.disabled(invalid)
            }.disabled(busy)
            Section {
                Picker("Afficher",selection:$filter) {
                    ForEach(["Tous","Modération","Équipe","Réservations"] + (owner ? ["Privé"]:[]),id:\.self){Text($0)}
                }
                ForEach(filtered){x in row(x)}
                if filtered.isEmpty {Text("Aucun élément").foregroundStyle(.secondary)}
            }
        }.navigationTitle("Espaces").task{await update("read")}.refreshable{await update("read")}
        .toolbar {Button("Actualiser",systemImage:"arrow.clockwise"){Task{await update("read")}}.disabled(busy)}
        .sheet(item:$preview){AuraPreview(item:$0)}
        .confirmationDialog("Retirer cet élément et ses réservations éventuelles ?",isPresented:Binding(get:{removing != nil},set:{if !$0{removing=nil}}),titleVisibility:.visible,presenting:removing){x in
            Button("Supprimer",role:.destructive){Task{await update("remove",x)}}
        }
    }
    private func row(_ x:AuraItem)->some View {
        VStack(alignment:.leading,spacing:9) {
            HStack {
                Text(auraLabels[x.kind] ?? x.kind).font(.caption.bold()).foregroundStyle(.secondary)
                Spacer()
                if let total=x.total {Text(String(total)+(x.capacity.map{" / \($0)"} ?? "")).monospacedDigit()}
                if x.kind=="rule",let n=x.capacity {Text("≥ \(n)")}
                if x.done {Text(x.kind=="crew" ? "Terminée":"Suspendu").font(.caption)}
            }
            if let id=x.person,let g=people.first(where:{$0.id==id}) {Text(g.name).font(.headline)}
            Text(x.body).textSelection(.enabled)
            if let start=x.starts {Text(Date(timeIntervalSince1970:start),format:.dateTime.day().month().hour().minute()).font(.footnote)}
            ViewThatFits(in:.horizontal) {
                HStack {actions(x)}
                VStack(alignment:.leading){actions(x)}
            }.buttonStyle(.bordered).controlSize(.small).disabled(busy)
        }.padding(.vertical,5)
    }
    @ViewBuilder private func actions(_ x:AuraItem)->some View {
        if x.format != nil {Button("Média"){Task{await update("media",x)}}}
        if !x.approved && x.kind != "message" {Button("Approuver"){Task{await update("approve",x)}}}
        if ["crew","room","menu","trip","rule"].contains(x.kind) {
            Button(x.done ? "Réactiver":x.kind=="crew" ? "Terminer":"Suspendre"){Task{await update("done",x)}}
        }
        if x.kind=="message",let person=x.person {Button("Répondre"){kind="reply";recipient=person}}
        Button("Supprimer",systemImage:"trash",role:.destructive){removing=x}.labelStyle(.iconOnly)
    }
    private func update(_ op:String,_ item:AuraItem?=nil)async {
        guard !busy,let client=desk.source as? Supabase else{return}
        busy=true;defer{busy=false}
        var payload:[String:Any]=["op":op]
        payload["id"]=item?.id.uuidString
        if op=="add" {
            payload["kind"]=kind;payload["body"]=topic.clean
            if personal {payload["person"]=recipient?.uuidString}
            if scheduled {payload["starts"]=time.timeIntervalSince1970}
            if limited {payload["capacity"]=Int(capacity)}
        }
        do {
            let data=try await client.rpc("aura_manage",["p_event":event.id.uuidString,"p_data":payload])
            let next=try JSONDecoder().decode(AuraResult.self,from:data)
            if op=="media" {preview=next.items.first}
            else {items=next.items}
            if op=="add" {topic="";capacity="";recipient=nil;filter="Tous"}
            note=""
        } catch {note="Action indisponible. Vérifiez la connexion, la date et les droits sur cet événement."}
    }
}
private struct AuraPreview:View {
    let item:AuraItem
    @State private var file:URL?
    @State private var player:AVPlayer?
    @Environment(\.dismiss) private var dismiss
    var body:some View {
        NavigationStack {
            Group {
                if item.format=="image/jpeg",let bytes=Data(base64Encoded:item.media ?? ""),let image=UIImage(data:bytes){Image(uiImage:image).resizable().scaledToFit()}
                else if let player {VideoPlayer(player:player)}
                else {Text("Média indisponible")}
            }.toolbar{Button("Fermer"){dismiss()}}
        }.onAppear {
            guard item.format != "image/jpeg",let bytes=Data(base64Encoded:item.media ?? "") else{return}
            let url=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension(item.format?.hasSuffix("webm")==true ? "webm":"mp4")
            do {try bytes.write(to:url,options:.completeFileProtection);file=url;player=AVPlayer(url:url)}catch{return}
        }.onDisappear {player?.pause();player=nil;if let file {try? FileManager.default.removeItem(at:file)}}
    }
}
