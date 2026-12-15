import SwiftUI
import Charts

struct AuraInsights:View {
    struct Breakdown:Decodable {
        struct Row:Decodable {let label,agent:String;let scans,admitted,duplicates:Int}
        let stations:[Row]
        let stay:Int?
    }
    @Environment(Desk.self) var desk
    @Environment(\.accessibilityReduceMotion) var reduced
    let event:Event
    let report:PulseReport
    let stamp:Date
    @State private var metrics:Breakdown?
    @State private var hour:Int?
    @State private var failure=false
    private var hours:[Int:Int] {
        var calendar=Calendar(identifier:.gregorian)
        calendar.timeZone=TimeZone(identifier:"Europe/Paris") ?? .current
        var totals=[Int:Int]()
        for m in report.minutes {totals[calendar.component(.hour,from:m.date),default:0]+=m.arrivals}
        return totals
    }
    private var sent:Int {
        let ids=Set(desk.people.map(\.id))
        return Set(desk.messages.receipts.filter{$0.status == .sent && ids.contains($0.guest)}.map(\.guest)).count
    }
    var body:some View {
        let totals=hours
        let maxHour=totals.max{$0.value<$1.value}
        let total=max(1,report.expected)
        let recent=Int(stamp.timeIntervalSince1970/60)
        let rate=report.minutes.filter{$0.minute>recent-10}.reduce(0){$0+$1.arrivals}
        let previous=report.minutes.filter{$0.minute>recent-20 && $0.minute<=recent-10}.reduce(0){$0+$1.arrivals}
        let remaining=max(0,report.expected-report.arrived)
        return VStack(alignment:.leading,spacing:10) {
            Text("Affluence · Paris").font(.headline)
            Text("\(report.arrived) arrivées sur \(report.expected) places. \(remaining) "+(stamp>=event.endsAt ? "absences.":"places encore attendues."))
            if let peak=maxHour {Text("Pic observé à \(peak.key) h · \(peak.value) entrées.")}
            LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:6)){
                ForEach(0..<24,id:\.self){h in
                    let n=totals[h] ?? 0
                    Button("\(h) h"){hour=h}.font(.caption2.bold()).frame(maxWidth:.infinity,minHeight:44)
                        .background(LensPalette.champagne.opacity(0.06+0.62*Double(n)/Double(max(1,maxHour?.value ?? 0))),in:RoundedRectangle(cornerRadius:10))
                        .overlay{if h==hour {RoundedRectangle(cornerRadius:10).stroke(.white)}}
                        .accessibilityLabel("\(h) heures, \(n) entrées")
                }
            }.buttonStyle(.plain)
            if let hour {Text("\(hour) h · \(totals[hour] ?? 0) passages entrants, tous jours cumulés.").font(.footnote)}
            if event.canScan && stamp>event.startsAt {
                if previous>=4 && rate*2<previous { Label("Ralentissement sur les dix dernières minutes",systemImage:"tortoise.fill").foregroundStyle(.orange) }
                if rate>0 && remaining>0 {
                    Text("À ce rythme · environ \(Int(ceil(Double(10*remaining)/Double(rate)))) min pour les dernières places. Projection sur 10 min, retours inclus.").font(.footnote)
                }
            }
            ProgressView(value:min(1,Double(report.arrived)/Double(total))).tint(LensPalette.champagne)
            LabeledContent("Demandes reçues",value:"\(desk.people.count)")
            LabeledContent("Billets envoyés par SMS ici",value:"\(sent)")
            Text("Les SMS sont comptés par fiche et par appareil. Les réponses peuvent aussi provenir du lien partagé.").font(.caption).foregroundStyle(.secondary)
            if let avg=metrics?.stay {LabeledContent("Séjour moyen terminé",value:"\(avg) min")}
            if let metrics {
                DisclosureGroup("Postes et portes") {
                    ForEach(Array(metrics.stations.enumerated()),id:\.offset){_,s in
                        VStack(alignment:.leading) {
                            Text(s.label+" · "+s.agent).bold()
                            Text("\(s.scans) contrôles · \(s.admitted) validés · \(s.duplicates) doublons").font(.caption)
                        }.frame(maxWidth:.infinity,alignment:.leading).padding(.vertical,4)
                    }
                }
            }
            if failure {Text("Statistiques des postes indisponibles.").font(.caption)}
        }.padding().panel().animation(reduced ? nil:.smooth(duration:0.23),value:hour)
        .task(id:Int(stamp.timeIntervalSince1970/60)){
            guard let client=desk.source as? Supabase else{return}
            do {
                let data=try await client.rpc("aura_insights",["p_event":event.id.uuidString])
                metrics=try JSONDecoder().decode(Breakdown.self,from:data);failure=false
            } catch {failure=true}
        }
    }
}
