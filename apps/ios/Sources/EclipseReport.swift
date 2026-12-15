import SwiftUI
import Charts

struct EclipseReport:View {
    @Environment(Desk.self) private var desk
    @Environment(\.accessibilityReduceMotion) private var reduced
    let event:Event
    let report:PulseReport
    @State private var cursor=1.0
    @State private var playing=false
    @State private var comparison:UUID?
    @State private var year=Calendar.current.component(.year,from:Date.now)
    private var others:[Event] {
        desk.data.events.filter{$0.id != event.id && $0.delegation==nil && $0.startsAt < event.startsAt}.sorted{$0.startsAt>$1.startsAt}
    }
    private var all:[Event] {
        desk.data.events.filter{$0.delegation==nil && Calendar.current.component(.year,from:$0.startsAt)==year && $0.endsAt <= Date.now}
    }
    private func guests(_ id:UUID)->[Guest] {desk.data.guests.filter{$0.eventId==id && $0.status == .accepted && !$0.absent}}
    private func total(_ e:Event)->Int {guests(e.id).reduce(0){$0+$1.arrived}}
    private func peak(_ e:Event)->Int? {
        var bins:[Int:Int]=[:]
        for g in guests(e.id) {
            if let d=g.usedAt {bins[Int(floor(d.timeIntervalSince(e.startsAt)/900)),default:0]+=g.arrived}
        }
        return bins.max{$0.value==$1.value ? $0.key>$1.key:$0.value<$1.value}?.key
    }
    private var marks:[Flow] {report.minutes.sorted{$0.minute<$1.minute}}
    var body:some View {
        List {
            Section("Passages par porte") {replay}
            if event.delegation==nil {
                Section("Comparer les soirées") {
                    Picker("Référence",selection:$comparison){
                        Text("Choisir").tag(nil as UUID?)
                        ForEach(others){Text($0.name).tag(Optional($0.id))}
                    }
                    if let other=others.first(where:{$0.id==comparison}) {
                        LabeledContent(event.name,value:String(report.arrived))
                        LabeledContent(other.name,value:String(total(other)))
                        if let n=peak(other) {
                            let date=event.startsAt.addingTimeInterval(Double(n)*900)
                            Text("Pic indicatif vers "+date.formatted(date:.omitted,time:.shortened)).bold()
                            Text("Projection du quart d’heure le plus chargé de la soirée de référence, aligné sur l’heure de début. Les groupes sont comptés au premier passage.").font(.caption)
                        }
                    } else if others.isEmpty { Text("Aucun événement précédent disponible.") }
                }
                Section("Mon année sur Eventy") {
                    Stepper(String(year),value:$year,in:2000...2100)
                    VStack(alignment:.leading,spacing:9) {
                        Text("\(all.reduce(0){$0+total($1)}) entrées").font(.largeTitle.bold()).contentTransition(.numericText())
                        Text("\(all.count) événement(s) terminé(s)")
                        if let top=all.max(by:{total($0)<total($1)}) {Text("Record · "+top.name+" · "+String(total(top)))}
                    }.frame(maxWidth:.infinity,alignment:.leading).padding().background(.indigo.gradient,in:RoundedRectangle(cornerRadius:20)).foregroundStyle(.white)
                    Text("Bilan des fiches encore conservées sur ce compte.").font(.caption)
                }
            }
        }.navigationTitle("Temps forts").onAppear{comparison=others.first?.id}
        .task(id:playing) {
            guard playing else{return}
            while cursor<1 && !Task.isCancelled {
                do{try await Task.sleep(for:.milliseconds(120))}catch{return}
                cursor=min(1,cursor+0.016)
            }
            playing=false
        }
    }
    @ViewBuilder private var replay:some View {
        let series=marks
        if let first=series.first,let last=series.last {
            let time=first.minute+Int(Double(last.minute-first.minute)*cursor)
            let prefix=series.prefix{$0.minute<=time}
            let doors=Dictionary(grouping:prefix,by:\.door)
            let inside=prefix.reduce(0){$0+$1.arrivals-$1.departures}
            LabeledContent(Date(timeIntervalSince1970:Double(time)*60).formatted(date:.abbreviated,time:.shortened),value:"\(max(0,inside)) sur place")
                .monospacedDigit().contentTransition(.numericText())
            if let capacity=event.capacity,capacity>0,Double(inside)/Double(capacity)>=0.9 {
                Label("Jauge à 90 % ou plus",systemImage:"exclamationmark.triangle").foregroundStyle(.orange)
            }
            Chart(doors.keys.sorted(),id:\.self){door in
                BarMark(x:.value("Entrées",doors[door,default:[]].reduce(0){$0+$1.arrivals}),y:.value("Porte",door))
                    .foregroundStyle(.indigo.gradient).cornerRadius(5)
            }.frame(height:CGFloat(max(2,doors.count))*42).animation(reduced ? nil:.linear(duration:0.11),value:cursor)
            if first.minute != last.minute {
                Slider(value:$cursor,in:0...1,onEditingChanged:{_ in playing=false}).accessibilityLabel("Heure du bilan")
                if !reduced {
                    Button(playing ? "Pause":"Rejouer"){if cursor>=1{cursor=0};playing.toggle()}
                }
            }
        } else {Text("Le premier passage lancera le graphique.")}
    }
}
