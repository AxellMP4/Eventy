import SwiftUI

struct EchoControl: View {
    @Environment(Desk.self) private var desk
    @Environment(\.accessibilityReduceMotion) private var reduced
    @AppStorage("echoFlow") private var threshold=12
    @State private var loaded=false
    @State private var plan=Planning()
    @State private var op=""
    @State private var compare:UUID?
    let event:Event
    let report:PulseReport
    let stamp:Date?
    private var minute:Int {Int((stamp ?? Date.now).timeIntervalSince1970/60)}
    private var recent:[Flow] {report.minutes.filter{$0.minute>minute-5 && $0.minute<=minute}}
    private var doors:[String] {Set(report.minutes.map(\.door)).sorted()}
    private var operators:[String] {Set(desk.feed.compactMap(\.operatorCode)).sorted()}
    private func total(_ key:String)->Int {plan.data.posts.filter{$0.kind==key}.reduce(0){$0+$1.amount}}
    private var balance:String {(Double(total("budget")+total("income")-total("cost"))/100).formatted(.currency(code:"EUR"))}
    private var forecast:Int {
        let recentRate=recent.reduce(0){$0+$1.arrivals}
        let previous=report.minutes.filter{$0.minute>minute-10 && $0.minute<=minute-5}.reduce(0){$0+$1.arrivals}
        return min(max(0,report.expected-report.arrived),max(0,recentRate+(recentRate-previous)/2))
    }
    private var summary:String {
        let budget=loaded && plan.message.isEmpty ? balance : "indisponible"
        return "\(event.name) · \(event.ticketDates)\n\(report.arrived) arrivées sur \(report.expected) attendues · \(report.inside) sur place\n\(max(0,report.expected-report.arrived)) non pointés · Budget disponible \(budget)\n\(recent.reduce(0){$0+$1.arrivals}) arrivées sur les 5 dernières minutes."
    }
    var body:some View {
        List {
            Section("Bilan") {
                if let stamp {Text(stamp,style:.time).foregroundStyle(.secondary)}
                Text(summary)
                ShareLink(item:summary)
            }
            Section("Flux par porte · 5 minutes") {
                Stepper("Alerte à \(threshold) entrées/min",value:$threshold,in:1...200)
                ForEach(doors,id:\.self){door in
                    let count=recent.filter{$0.door==door}.reduce(0){$0+$1.arrivals}
                    let high=count>=threshold*5
                    VStack(alignment:.leading){
                        LabeledContent(door,value:"\(count) passages")
                        ProgressView(value:min(1,Double(count)/Double(threshold*5))).tint(high ? .orange : event.passInk)
                            .animation(reduced ? nil : .smooth,value:count)
                        if high { Label("Forte affluence",systemImage:"exclamationmark.triangle").foregroundStyle(.orange) }
                    }
                }
                if doors.isEmpty { Text("En attente des premiers passages.") }
                if event.endsAt > Date.now && !recent.isEmpty {
                    LabeledContent("Prochaines 5 minutes",value:"≈ \(forecast) arrivées")
                    Text("Projection indicative sur deux périodes de 5 minutes, limitée aux places restantes.").font(.caption)
                }
            }
            Section("Comparer les présences") {
                Picker("Événement",selection:$compare){
                    Text("Choisir").tag(UUID?.none)
                    ForEach(desk.data.events.filter{$0.id != event.id && $0.delegation==nil}){e in Text(e.name).tag(Optional(e.id))}
                }
                if let compare {
                    let others=desk.data.guests.filter{$0.eventId==compare && $0.status == .accepted}
                    let actual=others.reduce(0){$0+$1.arrived}
                    let expected=others.reduce(0){$0+$1.seats}
                    LabeledContent(event.name,value:"\(report.arrived) / \(report.expected)")
                    LabeledContent("Comparaison",value:"\(actual) / \(expected)")
                }
            }
            Section("Journal des opérateurs") {
                Picker("Poste",selection:$op){ Text("Tous").tag("");ForEach(operators,id:\.self){Text($0)} }
                ForEach(desk.feed.filter{op.isEmpty || $0.operatorCode==op}.prefix(100)){a in
                    VStack(alignment:.leading){
                        Text(a.label)
                        Text([a.createdAt.formatted(date:.omitted,time:.standard),a.operatorCode,a.door].compactMap{$0}.joined(separator:" · ")).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }.navigationTitle("Contrôle").task{await plan.send(desk,event);loaded=true}
    }
}
