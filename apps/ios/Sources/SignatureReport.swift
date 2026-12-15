import SwiftUI
import UIKit

struct DoorRoute:Decodable,Hashable {
    let origin,destination:String
    let total:Int
}

struct SignatureReport:View {
    let report:PulseReport
    let event:Event
    let stamp:Date
    let stale:Bool
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.scenePhase) private var phase
    @State private var selected:String?
    @State private var index=0
    @State private var playing=false
    @State private var pdf:URL?
    @State private var failed=false
    private var doors:[String] { Array(Set(report.minutes.map(\.door))).sorted() }
    private var moments:[Int] { Array(Set(report.minutes.map(\.minute))).sorted() }
    private var routes:[DoorRoute] { (report.routes ?? []).filter{ selected==nil || $0.origin==selected || $0.destination==selected }.sorted{$0.total>$1.total} }
    var body:some View {
        VStack(alignment:.leading,spacing:14) {
            Text("Parcours entre portes").font(.headline)
            if doors.isEmpty {Text("Aucun passage enregistré.").foregroundStyle(.secondary)}
            else {
                ScrollView(.horizontal,showsIndicators:false) {
                    HStack {
                        Button("Toutes"){selected=nil}.buttonStyle(.bordered)
                        ForEach(doors,id:\.self) { d in
                            Button(d){selected=d}.buttonStyle(.bordered).tint(selected==d ? LensPalette.champagne:.ice)
                        }
                    }
                }
                if routes.isEmpty { Text("Aucun billet contrôlé à deux portes différentes pour cette sélection.").font(.caption) }
                else {
                    ForEach(routes,id:\.self) { route in
                        HStack {
                            Button(route.origin){selected=route.origin}
                            Capsule().fill(LensPalette.champagne.opacity(0.65))
                                .frame(height:min(11,2+CGFloat(route.total)))
                            Image(systemName:"arrow.right")
                            Button(route.destination){selected=route.destination}
                            Text("×\(route.total)").monospacedDigit()
                        }.font(.subheadline)
                    }
                    Text("Chaque flèche relie deux contrôles successifs d’un même billet, sorties comprises.").font(.caption)
                }
                replay
            }
            Divider()
            if let pdf {
                ShareLink(item:pdf) { Label("Partager le rapport PDF",systemImage:"square.and.arrow.up") }
                Button("Régénérer avec les derniers chiffres"){generate()}.disabled(stale)
            } else {
                Button("Créer le bilan PDF",systemImage:"doc.richtext"){generate()}.disabled(stale)
            }
            if failed {Text("Écriture du PDF impossible.").foregroundStyle(.orange)}
            Text("Bilan agrégé, sans noms d’invités ni QR. Préparé automatiquement ici après la clôture.").font(.caption).foregroundStyle(.secondary)
        }.padding().panel()
         .task(id:event.archived || stamp>=event.endsAt) {
             if !stale && pdf==nil && (event.archived || stamp>=event.endsAt) {generate()}
         }
         .onDisappear{playing=false;discard()}
    }
    private var replay:some View {
        let times=moments
        let cursor=times.isEmpty ? 0 : times[min(index,times.count-1)]
        let at=Date(timeIntervalSince1970:Double(cursor)*60)
        let changes=report.minutes.filter{$0.minute==cursor && (selected==nil || $0.door==selected)}
        let entered=changes.reduce(0){$0+$1.arrivals}
        let left=changes.reduce(0){$0+$1.departures}
        return VStack(alignment:.leading,spacing:8) {
            Text("Revivre la soirée").font(.headline)
            Text(at.eventyTime).font(.subheadline.monospacedDigit())
            HStack {
                Label("\(entered) entrées",systemImage:"arrow.down.left")
                Spacer()
                Label("\(left) sorties",systemImage:"arrow.up.right")
            }.font(.headline.monospacedDigit()).contentTransition(.numericText())
            if times.count>1 {
                Slider(value:Binding(get:{Double(min(index,times.count-1))},set:{playing=false;index=Int($0)}),in:0...Double(times.count-1),step:1)
                    .accessibilityLabel("Minute de passage")
                Button(playing ? "Pause":"Lire les minutes actives",systemImage:playing ? "pause.fill":"play.fill"){
                    if index>=times.count-1 {index=0}
                    playing.toggle()
                }
            }
        }.task(id:playing){
            while playing && !Task.isCancelled {
                do {try await Task.sleep(for:.milliseconds(850))} catch{return}
                if index>=times.count-1 || phase != .active {playing=false;return}
                withAnimation(reduced ? nil:.smooth(duration:0.32)){index+=1}
            }
        }
    }
    private func discard(){
        if let pdf {try? FileManager.default.removeItem(at:pdf)}
        pdf=nil
    }
    private func generate() {
        discard()
        do {pdf=try SignaturePDF.write(report,event,stamp);failed=false}
        catch {failed=true}
    }
}

@MainActor private enum SignaturePDF {
    static func write(_ report:PulseReport,_ event:Event,_ stamp:Date)throws->URL {
        let url=FileManager.default.temporaryDirectory.appendingPathComponent("Eventy-Bilan-\(UUID().uuidString).pdf")
        let renderer=UIGraphicsPDFRenderer(bounds:CGRect(x:0,y:0,width:595,height:842))
        let data:Data=renderer.pdfData { ctx in
            var page=0
            var y:CGFloat=0
            func start() {
                page+=1;ctx.beginPage()
                let rect=CGRect(x:0,y:0,width:595,height:72)
                UIColor(red:0.08,green:0.07,blue:0.15,alpha:1).setFill();ctx.cgContext.fill(rect)
                ("EVENTY    /    SIGNATURE                                     BILAN      \(page)" as NSString).draw(at:CGPoint(x:38,y:26),withAttributes:[.font:UIFont.boldSystemFont(ofSize:14),.foregroundColor:UIColor.white])
                y=94
            }
            func line(_ value:String,_ heading:Bool=false) {
                let font=heading ? UIFont.boldSystemFont(ofSize:15):UIFont.monospacedDigitSystemFont(ofSize:11,weight:.regular)
                let attrs:[NSAttributedString.Key:Any]=[.font:font,.foregroundColor:UIColor.black]
                let s=value.replacingOccurrences(of:"\n",with:" ") as NSString
                let h=ceil(s.boundingRect(with:CGSize(width:515,height:800),options:.usesLineFragmentOrigin,attributes:attrs,context:nil).height)+4
                if y+h+(heading ? 42:0)>800 {start()}
                if heading {y+=10}
                s.draw(in:CGRect(x:40,y:y,width:515,height:h),withAttributes:attrs)
                y+=h+5
            }
            start()
            line(event.name,true);line(event.venue);line(event.ticketDates+" · Paris")
            line("Données au "+stamp.eventyTime)
            line("\(report.expected) attendus   /   \(report.arrived) arrivés   /   \(report.inside) sur place",true)
            line("\(report.open) alertes ouvertes · \(report.stations) postes actifs")
            line("Catégories    /    attendus · arrivés · présents",true)
            for g in report.groups {line("\(g.category)     \(g.expected) · \(g.arrived) · \(g.inside)")}
            line("Journal agrégé",true)
            for (key,n) in (report.actions ?? [:]).sorted(by:{$0.key<$1.key}) { line("\(Activity(eventId:event.id,targetId:nil,action:key).label)     \(n)") }
            line("Parcours de billets entre deux contrôles",true)
            for route in report.routes ?? [] {line("\(route.origin) → \(route.destination)     \(route.total)")}
            line("Chronologie par porte    /    entrées · sorties",true)
            for m in report.minutes {line("\(m.date.eventyTime)    \(m.door)    +\(m.arrivals)    −\(m.departures)")}
        }
        try data.write(to:url,options:[.atomic,.completeFileProtection])
        return url
    }
}
