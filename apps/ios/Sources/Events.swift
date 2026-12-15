import SwiftUI

struct EventPicker: View {
    @Environment(Desk.self) private var desk
    var body: some View {
        Menu {
            ForEach(desk.data.events) { e in
                Button { desk.activeID = e.id } label: {
                    if desk.activeID == e.id { Label(e.name,systemImage:"checkmark") }
                    else { Text(e.name) }
                }
            }
        } label: {
            HStack {
                Image(systemName:"calendar")
                Text(desk.event?.name ?? "Choisir un événement").bold()
                Spacer()
                Image(systemName:"chevron.up.chevron.down").font(.caption)
            }.frame(minHeight:44)
        }
    }
}

struct EmptyEvents: View {
    @State private var new = false
    var body: some View {
        ContentUnavailableView {
            Label("Premier événement",systemImage:"calendar.badge.plus")
        } description: { Text("Créez un événement pour recevoir vos premières demandes.") }
        actions: {
            Button("Créer un événement") { new = true }.buttonStyle(.borderedProminent)
        }.sheet(isPresented:$new) { EventEditor(event:Event(),new:true) }
    }
}

struct Home: View {
    @Environment(Desk.self) private var desk
    @State private var new = false
    @State private var edit: Event?
    @AppStorage("portal") private var portal = ""
    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:18) {
                if let e = desk.event {
                    EventPicker()
                    VStack(alignment:.leading,spacing:12) {
                        HStack {
                            Text(e.state.uppercased()).font(.caption.bold()).tracking(1.6)
                            Spacer()
                            Button { edit = e } label: { Image(systemName:"slider.horizontal.3")
                                .frame(width:44,height:44).accessibilityLabel("Modifier l’événement") }
                        }
                        Text(e.startsAt.formatted(.dateTime.weekday(.wide).day().month(.wide).hour().minute().locale(Locale(identifier:"fr_FR"))))
                            .font(.title2.bold())
                        Label(e.venue,systemImage:"mappin.and.ellipse").font(.subheadline)
                        Divider()
                        HStack {
                            Label(e.open ? "Demandes ouvertes" : "Demandes fermées",
                                  systemImage:e.open ? "envelope.open" : "lock")
                            Spacer()
                            if let cap = e.capacity { Text("\(max(0,cap-desk.count(.accepted))) places libres") }
                        }.font(.caption.bold())
                        if let cap = e.capacity {
                            ProgressView(value:Double(desk.count(.accepted)),total:Double(cap)).tint(.ice)
                        }
                    }.padding(20).background {
                        ZStack(alignment:.topTrailing) {
                            LinearGradient(colors:[Color(red:0.11,green:0.22,blue:0.39),.surface],startPoint:.topTrailing,endPoint:.bottomLeading)
                            Image(systemName:"moon.stars.fill").font(.system(size:110)).opacity(0.08).offset(x:-55,y:6)
                        }.clipShape(RoundedRectangle(cornerRadius:24))
                    }
                    LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:10) {
                        metric("En attente",desk.count(.pending),"clock.fill",.orange,.pending)
                        metric("Acceptés",desk.count(.accepted),"person.fill.checkmark",.mint,.accepted)
                        metric("Entrées",desk.people.filter { $0.usedAt != nil }.count,"qrcode",.ice,nil)
                        metric("Refusés",desk.count(.declined),"person.fill.xmark",.red,.declined)
                    }
                    Button { desk.tab = 3 } label: {
                        Label("Scanner un billet",systemImage:"qrcode.viewfinder")
                            .font(.headline).frame(maxWidth:.infinity).padding(.vertical,4)
                    }.buttonStyle(.borderedProminent).controlSize(.large).foregroundStyle(Color.ink).disabled(!e.canScan)
                    if e.published && !desk.demo {
                        if let url = URL.portal(portal) {
                            ShareLink(item:url.appending(path:"i/"+e.slug.uuidString.lowercased())) {
                                Label("Partager l’invitation",systemImage:"square.and.arrow.up").frame(maxWidth:.infinity,minHeight:44)
                            }
                        } else { Text("Configurez le portail dans Réglages pour partager le lien.").font(.footnote).foregroundStyle(.secondary) }
                    }
                    HStack {
                        Text("Activité récente").font(.headline)
                        Spacer()
                        Button("Tout voir") { desk.tab = 4 }
                    }
                    if desk.feed.isEmpty { Text("Aucune activité pour le moment.").foregroundStyle(.secondary) }
                    ForEach(desk.feed.prefix(3)) { item in ActivityRow(item:item) }
                    if let date = desk.synced {
                        Text("Actualisé à \(date.formatted(date:.omitted,time:.standard))").font(.caption).foregroundStyle(.secondary)
                    }
                } else { EmptyEvents() }
            }.padding()
        }.background(Color.ink).navigationTitle("Vue d’ensemble")
        .refreshable { await desk.refresh() }
        .toolbar {
            ToolbarItem(placement:.topBarLeading) {
                Button { new = true } label: { Image(systemName:"plus.circle.fill").accessibilityLabel("Créer un événement") }
            }
        }
        .sheet(isPresented:$new) { EventEditor(event:Event(),new:true) }
        .sheet(item:$edit) { EventEditor(event:$0,new:false) }
    }
    private func metric(_ label: String,_ value: Int,_ symbol: String,_ color: Color,_ status: Status?) -> some View {
        Button {
            if let status { desk.filter = status; desk.tab = 2 }
            else { desk.tab = 4 }
        } label: {
            VStack(alignment:.leading,spacing:6) {
                HStack { Text(value,format:.number).font(.system(.title,design:.rounded,weight:.bold)).monospacedDigit()
                    Spacer(); Image(systemName:symbol).foregroundStyle(color) }
                Text(label).font(.subheadline).foregroundStyle(.secondary)
            }.padding(16).background(Color.surface,in:RoundedRectangle(cornerRadius:18))
        }.buttonStyle(.plain)
    }
}

struct EventsView: View {
    @Environment(Desk.self) private var desk
    @State private var query = ""
    @State private var archived = false
    @State private var editor: Event?
    @State private var creating = false
    var body: some View {
        List {
            Picker("État",selection:$archived) {
                Text("Événements").tag(false)
                Text("Archives").tag(true)
            }.pickerStyle(.segmented).listRowBackground(Color.clear)
            let rows = desk.data.events.filter { e in
                e.archived == archived && (query.isEmpty || (e.name+" "+e.venue).localizedStandardContains(query))
            }
            if rows.isEmpty {
                if desk.data.events.isEmpty { EmptyEvents() }
                else { ContentUnavailableView("Aucun résultat",systemImage:"calendar") }
            }
            ForEach(rows) { e in
                HStack {
                    Button { desk.select(e.id) } label: {
                        VStack(alignment:.leading,spacing:8) {
                            Text(e.state.uppercased()).font(.caption2.bold()).tracking(1.1).foregroundStyle(Color.ice)
                            Text(e.name).font(.title3.bold())
                            Text(e.startsAt.eventyTime).font(.subheadline)
                            Text(e.venue).font(.subheadline).foregroundStyle(.secondary)
                            let guests = desk.data.guests.filter { $0.eventId == e.id }
                            Text("\(guests.filter{$0.status == .accepted}.count) acceptés · \(guests.filter{$0.status == .pending}.count) en attente").font(.caption)
                        }.frame(maxWidth:.infinity,alignment:.leading).padding(.vertical,8).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                    Button { creating = false; editor = e } label: {
                        Image(systemName:"pencil.circle").font(.title2).frame(width:44,height:44).accessibilityLabel("Modifier "+e.name)
                    }.buttonStyle(.borderless)
                }.listRowBackground(Color.surface)
            }
        }.scrollContentBackground(.hidden).background(Color.ink)
        .searchable(text:$query,prompt:"Nom ou lieu").navigationTitle("Événements")
        .refreshable { await desk.refresh() }
        .toolbar { Button { creating = true; editor = Event() } label: { Label("Créer",systemImage:"plus") } }
        .sheet(item:$editor) { EventEditor(event:$0,new:creating) }
    }
}

struct EventEditor: View {
    @Environment(Desk.self) private var desk
    @Environment(\.dismiss) private var dismiss
    @State var event: Event
    let new: Bool
    @State private var deleting = false
    @State private var error: String?
    var body: some View {
        NavigationStack {
            Form {
                Section("Informations") {
                    TextField("Nom de l’événement",text:$event.name)
                    TextField("Lieu",text:$event.venue)
                    DatePicker("Début",selection:$event.startsAt)
                    DatePicker("Fin",selection:$event.endsAt)
                    TextField("Capacité facultative",value:$event.capacity,format:.number).keyboardType(.numberPad)
                }
                Section("Invitation") {
                    Toggle("Publier l’événement",isOn:$event.published)
                    Toggle("Ouvrir les demandes",isOn:$event.registrationOpen).disabled(!event.published)
                    Toggle("Date limite personnalisée",isOn:Binding(get:{event.deadline != nil},set:{event.deadline = $0 ? event.startsAt : nil}))
                    if event.deadline != nil {
                        DatePicker("Clôture",selection:Binding(get:{event.deadline ?? event.startsAt},set:{event.deadline = $0}))
                    } else { Text("Clôture au début de l’événement.").font(.caption) }
                }.disabled(event.archived)
                if !new {
                    Section {
                        Toggle("Archiver et fermer",isOn:$event.archived)
                        Button("Supprimer l’événement",role:.destructive) { deleting = true }
                    }
                }
                if let error { Text(error).foregroundStyle(.red) }
            }.navigationTitle(new ? "Nouvel événement" : "Modifier").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement:.confirmationAction) { Button("Enregistrer") { commit() }.disabled(desk.busy) }
            }
            .confirmationDialog("Supprimer l’événement, les invités et leurs billets ?",isPresented:$deleting,titleVisibility:.visible) {
                Button("Tout supprimer",role:.destructive) {
                    Task {
                        if await desk.change({ try await desk.source.remove(event:event.id,guest:nil) }) { dismiss() }
                        else { error = desk.message; desk.message = nil }
                    }
                }
            }
        }.interactiveDismissDisabled(desk.busy)
    }
    private func commit() {
        event.name = event.name.clean
        event.venue = event.venue.clean
        guard (1...100).contains(event.name.count), (1...200).contains(event.venue.count),
              event.endsAt > event.startsAt, (event.deadline ?? event.startsAt) <= event.endsAt,
              (event.capacity ?? 1) > 0 else { error = "Vérifiez le nom, le lieu, les horaires et la capacité."; return }
        if event.archived { event.published = false }
        if !event.published { event.registrationOpen = false }
        Task {
            if await desk.change({
                let id = try await desk.source.save(event,new:new)
                desk.activeID = id
            }) { dismiss() }
            else { error = desk.message; desk.message = nil }
        }
    }
}

struct ActivityRow: View {
    @Environment(Desk.self) private var desk
    let item: Activity
    var body: some View {
        HStack(spacing:12) {
            Image(systemName:item.action.hasPrefix("scan_") ? "qrcode" : "clock.arrow.circlepath").foregroundStyle(Color.ice)
            VStack(alignment:.leading) {
                Text(item.label).font(.subheadline.bold())
                if let id = item.targetId, let g = desk.data.guests.first(where: { $0.id == id || $0.ticketId == id }) {
                    Text(g.name).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            Text(item.createdAt,format:.relative(presentation:.named)).font(.caption).foregroundStyle(.secondary)
        }.padding(.vertical,4)
    }
}

struct HistoryView: View {
    @Environment(Desk.self) private var desk
    @State private var scans = false
    var body: some View {
        List {
            EventPicker()
            Toggle("Scans uniquement",isOn:$scans)
            let rows = desk.feed.filter { !scans || $0.action.hasPrefix("scan_") }
            if rows.isEmpty { ContentUnavailableView("Aucune activité",systemImage:"clock") }
            ForEach(rows) { item in ActivityRow(item:item) }
        }.navigationTitle("Activité").refreshable { await desk.refresh() }
    }
}
