import SwiftUI
import CryptoKit

struct VisionDesk:View {
    @Environment(Desk.self) var desk
    @Environment(\.dismiss) var dismiss
    @Environment(\.scenePhase) var phase
    let event:Event
    let door:String
    let connected:Bool
    let privacy:Bool
    @State private var localTask:Task<Set<String>,Never>?
    @State private var found:[String]=[]
    @State private var pending:[String]=[]
    @State private var reviewed=Set<String>()
    @State private var results:[String]=[]
    @State private var busy=false
    @State private var failed=false
    @State private var generation=UUID()
    private var allowed:Bool {event.canScan && desk.activeID==event.id && phase == .active}
    var body:some View {
        NavigationStack {
            VStack(spacing:14) {
                Text(event.name+" · "+door).font(.headline)
                if allowed && !failed && pending.isEmpty && !busy {
                    Camera(read:{_ in},failed:{failed=true},batch:{ codes in
                        var unique=[String]()
                        for code in codes where ScannerView.isTicket(code) && !unique.contains(code) {unique.append(code)}
                        let next=Array(unique.prefix(6))
                        if next != found {found=next}
                    }).frame(minHeight:200,maxHeight:325).clipShape(RoundedRectangle(cornerRadius:28))
                    Text("Cadrez jusqu’à six billets distincts. Seuls les QR de billet sont reconnus.").font(.caption)
                    Button("Examiner \(found.count) billet(s)") {pending=found;found=[];results=[]}
                        .buttonStyle(.borderedProminent).disabled(found.isEmpty)
                } else if failed {Text("Caméra indisponible.")}
                if !pending.isEmpty {
                    Text("\(pending.count) billet(s) · toutes les places restantes").font(.headline)
                    if connected {
                        Button("Confirmer les entrées à cette porte"){Task{await process()}}.buttonStyle(.borderedProminent).disabled(!allowed || busy || desk.stale)
                    } else {
                        Text("Hors connexion · aucune admission. Les autres postes et les révocations ne sont pas visibles.").foregroundStyle(.orange)
                        Button("Prélecture locale uniquement"){Task{await localRead()}}.disabled(busy)
                    }
                    Button("Annuler"){pending=[]}.disabled(busy)
                }
                if busy {ProgressView()}
                ScrollView {
                    ForEach(Array(results.enumerated()),id:\.offset){idx,text in
                        Text("\(idx+1) · "+text).frame(maxWidth:.infinity,alignment:.leading).padding(10).panel()
                    }
                }
            }.padding().navigationTitle("Vision · Groupe").navigationBarTitleDisplayMode(.inline)
             .toolbar{Button("Fermer"){dismiss()}.disabled(busy)}
        }.tint(LensPalette.champagne).interactiveDismissDisabled(busy)
         .onChange(of:phase){if phase != .active {localTask?.cancel();generation=UUID();pending=[];found=[];results=[]}}
         .onDisappear{localTask?.cancel();generation=UUID()}
    }
    private func localRead() async {
        guard !busy, allowed else {return}
        let key=generation
        let codes=pending
        let candidates=desk.people.compactMap { guest -> (UUID,Bool)? in
            guard let id=guest.ticketId else{return nil}
            return (id,guest.status == .accepted && guest.remaining>0)
        }
        busy=true
        defer { busy=false }
        // Read each Keychain item at most once for the whole lot, off the UI thread.
        let work=Task.detached(priority:.utility) {
            let wanted=Set(codes)
            var found=Set<String>()
            for (id,accepted) in candidates where accepted {
                if Task.isCancelled || found.count == wanted.count {break}
                if let code=Vault.read(id.uuidString), wanted.contains(code) {found.insert(code)}
            }
            return found
        }
        localTask=work
        let known=await work.value
        localTask=nil
        guard generation==key,allowed,!work.isCancelled else{return}
        results=codes.map{code in
            let digest=SHA256.hash(data:Data(code.utf8)).description
            if !reviewed.insert(digest).inserted {return "Déjà présenté dans cette session · à revérifier"}
            return known.contains(code) ? "Référence locale connue · rescan requis":"Inconnu ou utilisé · contrôle en ligne requis"
        }
        pending=[]
    }
    private func process()async {
        guard !busy,let client=desk.source as? Supabase,connected else{return}
        let key=generation
        let batch=pending
        busy=true;pending=[];results=[]
        defer{busy=false;Task{await desk.refresh()}}
        for value in batch {
            guard key==generation,allowed,connected else{break}
            do {
                let r=try await client.gate(value,event:event.id,door:door,leaving:false,count:0,request:UUID())
                guard key==generation else{return}
                let name=privacy ? "":(r.name ?? "")+" · "
                results.append(name+Entry.label(r.result)+(r.result=="valid" ? " · \(r.seats ?? 1) place(s)":""))
                Feedback.shared.scan(r.result,audible:false)
            } catch {
                if key==generation {results.append("Réponse incertaine · lot interrompu. Consultez le journal.")}
                return
            }
        }
    }
}
