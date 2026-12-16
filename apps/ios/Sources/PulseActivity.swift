import SwiftUI
import Charts

struct PulseGroup:Decodable {
    let category:String
    var expected=0,arrived=0,inside=0
}
struct Flow:Decodable {
    let minute:Int,door:String,arrivals:Int,departures:Int
    var date:Date {Date(timeIntervalSince1970:Double(minute)*60)}
}
struct PulseReport:Decodable {
    var routes:[DoorRoute]?
    var duplicates:Int?
    var actions:[String:Int]?
    var stations=0,open=0
    var groups:[PulseGroup]=[]
    var minutes:[Flow]=[]
    var inside:Int {groups.reduce(0){$0+$1.inside}}
    var expected:Int {groups.reduce(0){$0+$1.expected}}
    var arrived:Int {groups.reduce(0){$0+$1.arrived}}
    static func local(_ guests:[Guest])->Self {
        var report=Self()
        for g in guests where g.status == .accepted {
            let present=g.usedAt==nil ? 0:g.seats
            let key=g.badge.isEmpty ? "Standard":g.badge
            if !report.groups.contains(where:{$0.category==key}) {report.groups.append(PulseGroup(category:key))}
            if let i=report.groups.firstIndex(where:{$0.category==key}) {
                report.groups[i].expected+=g.seats;report.groups[i].inside+=present;report.groups[i].arrived+=present
            }
            if let stamp=g.usedAt {report.minutes.append(Flow(minute:Int(stamp.timeIntervalSince1970/60),door:"Accueil",arrivals:present,departures:0))}
        }
        report.minutes.sort{$0.minute<$1.minute}
        return report
    }
}
extension Desk {
    func report(_ id:UUID) async throws -> PulseReport {
        guard let client=source as? Supabase else{return PulseReport.local(data.guests.filter{$0.eventId==id})}
        return try await client.pulse(id,["op":"stats"])
    }
}
struct HistoryView:View {
    @Environment(Desk.self) var desk
    @Environment(\.accessibilityReduceMotion) var reduced
    @Environment(\.scenePhase) var phase
    @State private var page=0
    @State private var report=PulseReport()
    @State private var error=false
    @State private var stamp:Date?
    @AppStorage("haptics") var haptics=true
    var body:some View {
        ScrollView {
            LazyVStack(alignment:.leading,spacing:14) {
                EventPicker()
                Picker("Activité",selection:$page) {
                    Text("Direct").tag(0);Text("Journal").tag(1);Text("Stats").tag(2);Text("Alertes").tag(3)
                }.pickerStyle(.segmented)
                if let event=desk.event {
                    if error {Label("Actualisation impossible",systemImage:"wifi.slash").foregroundStyle(.orange)}
                    if page==0 || page==2 {
                        NavigationLink { EchoControl(event:event,report:report,stamp:stamp).id(event.id) } label:{
                            Label("Contrôle · Flux et bilan",systemImage:"waveform.path.ecg").frame(maxWidth:.infinity).padding(12).liquid(event.passInk.opacity(0.14))
                        }
                        if let n=report.duplicates,n>=3 {
                            Button {page=3} label:{Label("\(n) billets déjà utilisés en 5 min",systemImage:"exclamationmark.triangle.fill").foregroundStyle(.orange)}.padding().panel()
                        }
                        if page==2 {
                            NavigationLink {EclipseReport(event:event,report:report)} label:{
                                Label("Rejouer les entrées et comparer",systemImage:"play.circle.fill").padding().frame(maxWidth:.infinity).liquid()
                            }
                            if !desk.demo && (event.delegation==nil || event.delegation=="editor") {
                                NavigationLink("Régie Éclipse · plan et équipe"){EclipseDesk(event:event)}
                            }
                        }
                        if let stamp,page==2 {AuraInsights(event:event,report:report,stamp:stamp).id(event.id)}
                        if let stamp, page==2 || event.archived || stamp>=event.endsAt {
                            SignatureReport(report:report,event:event,stamp:stamp,stale:error).id(event.id)
                        }
                        PulseCharts(report:report,event:event,live:page==0,stamp:stamp,issues:{page=3}).id(event.id)
                    } else {PulseLog(event:event,issues:page==3).id(event.id.uuidString+String(page))}
                } else {EmptyEvents()}
            }.padding(.horizontal,Layout.margin).padding(.vertical,12)
        }.eventyPage(desk.demo ? "Activité · Démo":"Activité")
        .toolbar {
            if let event=desk.event {
                NavigationLink {PulseControl(event:event).id(event.id)} label:{Text("Pulse").font(.subheadline.bold())}
            }
        }
        .animation(reduced ? nil:.smooth(duration:0.24),value:page)
        .sensoryFeedback(.warning,trigger:(report.duplicates ?? 0)>=3){_,v in v && haptics}
        .sensoryFeedback(.selection,trigger:page){_,_ in haptics}
        .onChange(of:desk.tab,initial:true){if desk.tab==4 && desk.scansOnly {page=1}}
        .onChange(of:desk.activeID){report=PulseReport();stamp=nil}
        .task(id:"\(desk.activeID?.uuidString ?? "")-\(desk.tab)-\(phase)-\(page)") {
            guard phase == .active,desk.tab==4 else{return}
            while !Task.isCancelled {
                await refresh()
                try? await Task.sleep(for:.seconds(10))
            }
        }.refreshable{await refresh()}
    }
    private func refresh() async {
        guard let id=desk.activeID else{return}
        do {
            let next=try await desk.report(id)
            guard !Task.isCancelled,desk.activeID==id else{return}
            report=next;error=false;stamp = .now
        } catch {if !Task.isCancelled {self.error=true}}
    }
}

struct PulseCharts:View {
    @Environment(Desk.self) var desk
    @Environment(\.accessibilityReduceMotion) var reduced
    let report:PulseReport
    let event:Event
    let live:Bool
    let stamp:Date?
    let issues:()->Void
    @State private var door=""
    @State private var selected:Int?
    @State private var compare:UUID?
    @State private var reference:PulseReport?
    private var series:[Flow] {
        let groups=Dictionary(grouping:report.minutes.filter{door.isEmpty || $0.door==door},by:\.minute)
        var values:[Flow]=[]
        for (minute,items) in groups {
            let ins=items.reduce(0){$0+$1.arrivals}
            let outs=items.reduce(0){$0+$1.departures}
            values.append(Flow(minute:minute,door:door,arrivals:ins,departures:outs))
        }
        return values.sorted{$0.minute<$1.minute}
    }
    var body:some View {
        if live {
            overview
            Button(action:issues) {
                HStack {Label("\(report.open) incident(s) ouvert(s)",systemImage:"exclamationmark.triangle")
                    Spacer();Image(systemName:"chevron.right")}
                    .padding().panel()
            }.tint(report.open==0 ? Color.mint:.orange)
        }
        graph
        radar
        if !live {
            VStack(alignment:.leading,spacing:14){
                Text("Présence par catégorie").font(.headline)
                ForEach(report.groups,id:\.category){g in
                    LabeledContent(g.category,value:"\(g.arrived)/\(g.expected) · \(max(0,g.expected-g.arrived)) absent(s)")
                    ProgressView(value:Double(g.arrived),total:Double(max(1,g.expected))).tint(.mint)
                }
                Picker("Comparer",selection:$compare) {
                    Text("Autre événement").tag(UUID?.none)
                    ForEach(desk.data.events.filter{$0.id != event.id}){Text($0.name).tag(Optional($0.id))}
                }
                if let reference {
                    LabeledContent(event.name,value:ratio(report))
                    LabeledContent("Référence",value:ratio(reference))
                }
            }.padding().panel().task(id:compare){
                reference=nil
                if let compare,let next=try? await desk.report(compare),!Task.isCancelled {reference=next}
            }
        }
    }
    func ratio(_ value:PulseReport)->String {value.expected==0 ? "—":"\(100*value.arrived/value.expected) %"}
    private var overview:some View {
        let minute=Int((stamp ?? .now).timeIntervalSince1970/60)
        let recent=report.minutes.filter{$0.minute>minute-5}
        let n=recent.reduce(0){$0+$1.arrivals}
        let exits=recent.reduce(0){$0+$1.departures}
        let waiting=max(0,report.expected-report.arrived)
        return VStack(alignment:.leading,spacing:13){
            HStack {
                Label("SUR PLACE",systemImage:"waveform.path.ecg").tracking(1.3).foregroundStyle(.mint)
                Spacer()
                if let stamp {Text(stamp,style:.time)} else {ProgressView()}
            }.font(.caption.bold())
            HStack(alignment:.firstTextBaseline) {
                Text("\(report.inside)").font(.system(size:58,weight:.bold,design:.rounded))
                    .monospacedDigit().contentTransition(.numericText()).animation(reduced ? nil:.snappy,value:report.inside)
                Text("/ \(event.capacity ?? report.expected)").font(.title2).foregroundStyle(.secondary)
                Spacer()
                Label("\(report.stations)",systemImage:"iphone.radiowaves.left.and.right").accessibilityLabel("\(report.stations) scanners actifs")
            }
            ProgressView(value:Double(report.inside),total:Double(max(1,report.inside,event.capacity ?? report.expected))).tint(.mint)
            Text("Sur 5 min · \(Double(n)/5,specifier:"%.1f") entrées/min · \(Double(exits)/5,specifier:"%.1f") sorties/min").font(.subheadline)
            if n>0 {
                Text("Intervalle moyen · \(300/n) s par arrivée")
                if waiting>0 && event.endsAt > .now {Text("Fin estimée à ce rythme · \(Date.now.addingTimeInterval(Double(waiting)*300/Double(n)),style:.time)")}
            }
        }.font(.caption).padding(20).background(LinearGradient(colors:[.indigo.opacity(0.44),Color.surface],startPoint:.topTrailing,endPoint:.bottomLeading),in:RoundedRectangle(cornerRadius:26))
    }
    private var graph:some View {
        let items=series
        let minute=selected ?? items.last?.minute ?? 0
        let visible=items.filter{$0.minute<=minute}
        let level=visible.reduce(0){$0+$1.arrivals-$1.departures}
        return VStack(alignment:.leading,spacing:12) {
            HStack {
                Text("Replay").font(.headline)
                Spacer()
                Picker("Porte",selection:$door){
                    Text("Toutes les portes").tag("")
                    ForEach(Set(report.minutes.map(\.door)).sorted(),id:\.self){Text($0).tag($0)}
                }.onChange(of:door){selected=nil}
            }
            if let first=items.first,let last=items.last {
                Text("\(Date(timeIntervalSince1970:Double(minute)*60),style:.time) · Solde des passages \(level)").monospacedDigit()
                Chart(items,id:\.minute){item in
                    BarMark(x:.value("Minute",item.minute),y:.value("Entrées",item.arrivals)).foregroundStyle(.mint)
                    BarMark(x:.value("Minute",item.minute),y:.value("Sorties",-item.departures)).foregroundStyle(.orange)
                    if item.minute==first.minute {RuleMark(x:.value("Sélection",minute)).foregroundStyle(.white)}
                }.chartXAxis(.hidden).chartXSelection(value:$selected).frame(height:142)
                if first.minute<last.minute {
                    Slider(value:Binding(get:{Double(minute)},set:{selected=Int($0)}),in:Double(first.minute)...Double(last.minute),step:1).accessibilityLabel("Minute du replay")
                }
                HStack{Text(first.date,style:.time);Spacer();Button("Dernier passage"){selected=nil};Spacer();Text(last.date,style:.time)}.font(.caption)
                Text("Entrées en menthe · sorties en orange").font(.caption).foregroundStyle(.secondary)
            } else {Text("Le premier passage apparaîtra ici.").foregroundStyle(.secondary)}
        }.padding().panel()
    }
    private func buckets(_ rows:[Flow],end:Int)->[Int] {
        var counts=Array(repeating:0,count:12)
        for flow in rows {
            let index=(end-flow.minute)/5
            if (0..<12).contains(index) {counts[11-index]+=flow.arrivals}
        }
        return counts
    }
    private var radar:some View {
        let doors=Dictionary(grouping:report.minutes,by:\.door)
        let end=report.minutes.last?.minute ?? 0
        return VStack(alignment:.leading,spacing:10) {
            Text("Radar · dernière heure de passages").font(.headline)
            ForEach(doors.keys.sorted(),id: \.self) { name in
                PulseHeat(name:name,bins:buckets(doors[name] ?? [],end:end))
            }
            Text("Une case par tranche de 5 min · intensité relative à chaque porte").font(.caption).foregroundStyle(.secondary)
        }.padding().panel()
    }
}

struct PulseLog:View {
    @Environment(Desk.self) var desk
    let event:Event
    let issues:Bool
    @State private var rows:[Activity]=[]
    @State private var query=""
    @State private var more=false
    @State private var issue:Activity?
    @State private var owner=""
    @State private var day=Date.now
    @State private var filter=false
    @State private var busy=false
    @State private var error=""
    @State private var cycle=UUID()
    @State private var revision=0
    var key:String {"\(query)|\(filter)|\(day)|\(desk.scansOnly)|\(revision)"}
    var body:some View {
        @Bindable var model=desk
        SearchBar(query:$query,placeholder:"Invité, porte, agent ou 20:30")
            .task(id:key){
                cycle=UUID();rows=[];more=false
                try? await Task.sleep(for:.milliseconds(250))
                if !Task.isCancelled {await load(next:false)}
            }
            .sheet(item:$issue){item in
                NavigationStack {
                    Form {
                        Text(item.label)
                        TextField("Responsable ou poste",text:$owner)
                        Button("Attribuer"){Task{await save(item,false)}}
                        Button(item.resolved==true ? "Rouvrir":"Marquer résolu"){Task{await save(item,item.resolved != true)}}
                    }.navigationTitle("Incident").toolbar{Button("Fermer"){issue=nil}}
                }.presentationDetents([.medium])
            }
        HStack {
            if !issues {Toggle("Scans",isOn:$model.scansOnly)}
            Toggle("Par date",isOn:$filter)
        }.toggleStyle(.button)
        if filter {DatePicker("Jour à Paris",selection:$day,displayedComponents:.date).environment(\.timeZone,Self.paris)}
        if !error.isEmpty {Text(error).foregroundStyle(.orange)}
        if !busy && rows.isEmpty {ContentUnavailableView(issues ? "Aucun incident":"Aucune activité",systemImage:issues ? "checkmark.shield":"clock")}
        ForEach(rows){item in
            if let i=rows.firstIndex(where:{$0.id==item.id}),i==0 || Self.date(rows[i-1].createdAt) != Self.date(item.createdAt) {
                Text(Self.date(item.createdAt)).font(.caption.bold()).foregroundStyle(.secondary)
            }
            VStack(alignment:.leading,spacing:6) {
                ActivityRow(item:item)
                Text([Self.clock(item.createdAt),item.door,item.operatorCode.map{"Agent "+$0},item.assignee].compactMap{$0}.joined(separator:" · ")).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                if issues {
                    Button(item.resolved==true ? "Résolu · rouvrir":"Attribuer ou résoudre") {owner=item.assignee ?? "";issue=item}
                        .tint(item.resolved==true ? .mint:.orange)
                }
            }.padding(14).panel()
        }
        if busy {ProgressView()}
        if more {Button("Charger la suite"){Task{await load(next:true)}}.disabled(busy)}
        Button("Actualiser",systemImage:"arrow.clockwise"){revision+=1}

    }
    static let paris=TimeZone(identifier:"Europe/Paris") ?? .current
    static func date(_ d:Date)->String {
        let f=DateFormatter()
        f.locale=Locale(identifier:"en_US_POSIX");f.timeZone=paris;f.dateFormat="yyyy-MM-dd"
        return f.string(from:d)
    }
    static func clock(_ d:Date)->String {d.formatted(Date.FormatStyle(date:.omitted,time:.standard,locale:Locale(identifier:"fr_FR"),timeZone:paris))}
    func save(_ item:Activity,_ resolved:Bool) async {
        defer{issue=nil}
        if let client=desk.source as? Supabase {
            do {
                let _:[String:String]=try await client.pulse(event.id,["op":"assign","id":item.id.uuidString,"assignee":owner,"resolved":resolved])
            }catch{self.error="Modification impossible";return}
        } else if let i=desk.data.activity.firstIndex(where:{$0.id==item.id}) {
            desk.data.activity[i].assignee=owner;desk.data.activity[i].resolved=resolved
        }
        revision+=1
    }
    func load(next:Bool) async {
        let current=cycle
        busy=true;error=""
        defer{if cycle==current {busy=false}}
        if let client=desk.source as? Supabase {
            var args:[String:Any]=["op":issues ? "issues":"log","query":query.clean,"scans":!issues && desk.scansOnly]
            if filter {args["day"]=Self.date(day)}
            if next,let last=rows.last {args["before"]=last.cursorTime;args["cursor"]=last.id.uuidString}
            do {
                let batch:[Activity]=try await client.pulse(event.id,args)
                guard current==cycle,!Task.isCancelled else{return}
                rows=next ? rows+batch:batch;more=batch.count==50
            }catch{if !Task.isCancelled {self.error="Journal indisponible"}}
        } else {
            rows=desk.feed.filter {item in
                let scan=item.action.hasPrefix("scan_")
                let match=issues ? scan && !["scan_valid","scan_exit"].contains(item.action):(!desk.scansOnly || scan)
                let name=desk.people.first{$0.id==item.targetId || $0.ticketId==item.targetId}?.name ?? ""
                return match && (!filter || Self.date(day)==Self.date(item.createdAt)) && (query.isEmpty || (name+Self.clock(item.createdAt)).localizedCaseInsensitiveContains(query))
            }
        }
    }
}

private struct PulseHeat:View {
    let name:String
    let bins:[Int]
    private func intensity(_ i:Int)->Double {
        0.08 + 0.92 * Double(bins[i]) / Double(max(1,bins.max() ?? 1))
    }
    var body:some View {
        LabeledContent(name,value:String(bins.reduce(0,+))+" entrées")
        HStack(spacing:4) {
            ForEach(0..<bins.count,id: \.self) { i in
                RoundedRectangle(cornerRadius:4).fill(Color.mint.opacity(intensity(i))).frame(height:26)
                    .accessibilityLabel(String(bins[i])+" entrées")
            }
        }
    }
}
