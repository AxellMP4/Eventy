import SwiftUI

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
    @Environment(\.dynamicTypeSize) private var type
    @State private var new = false
    @State private var edit: Event?
    @AppStorage("portal") private var portal = ""
    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:Layout.gap) {
                if let e = desk.event {
                    EventHero(event:e).overlay(alignment:.topTrailing) {
                        Button { edit = e } label: {
                            Image(systemName:"slider.horizontal.3").font(.body.bold())
                                .frame(width:38,height:38).background(.black.opacity(0.52),in:Circle())
                                .foregroundStyle(.white).frame(width:44,height:44)
                        }.accessibilityLabel("Modifier l’événement").padding(9)
                    }
                    .contextMenu {
                        Button("Modifier l’événement",systemImage:"pencil") { edit = e }
                        Button("Demandes en attente",systemImage:"person.2") {
                            desk.filter = .pending
                            desk.tab = 2
                        }
                        Button("Derniers scans",systemImage:"clock") {
                            desk.scansOnly = true
                            desk.tab = 4
                        }
                    }
                    gauges(e).id(e.id)
                    decisions
                    Trend(people:desk.people).id(e.id)
                    Button { desk.tab = 3 } label: {
                        Label("Scanner un billet",systemImage:"qrcode.viewfinder")
                            .font(.headline).frame(maxWidth:.infinity).padding(.vertical,4)
                    }.buttonStyle(.borderedProminent).controlSize(.large).foregroundStyle(Color.ink).disabled(!e.canScan)
                    HStack {
                        Label(e.open ? "Demandes ouvertes" : "Demandes fermées",systemImage:e.open ? "envelope.open" : "lock")
                        Spacer()
                        if let cap = e.capacity { Text("\(max(0,cap-desk.count(.accepted))) places libres") }
                    }.font(.caption.weight(.medium)).foregroundStyle(.secondary)
                    if e.published && !e.archived && e.endsAt > .now && !desk.demo {
                        if let url = URL.portal(portal) {
                            let invitation = url.appending(path:"i/"+e.slug.uuidString.lowercased())
                            HStack {
                                ShareLink(item:invitation) {
                                    Label("Partager l’invitation",systemImage:"square.and.arrow.up")
                                        .frame(maxWidth:.infinity,minHeight:44)
                                }
                                CopyLinkButton(url:invitation, label:"Copier le lien d’invitation")
                                    .labelStyle(.iconOnly)
                            }
                        } else { Text("Configurez le portail dans Réglages pour partager le lien.").font(.footnote).foregroundStyle(.secondary) }
                    }
                    HStack {
                        Text("Activité récente").font(.headline)
                        Spacer()
                        Button("Tout voir") { desk.tab = 4 }.font(.subheadline)
                    }.padding(.top,6)
                    if desk.feed.isEmpty { Text("Aucune activité pour le moment.").foregroundStyle(.secondary) }
                    ForEach(desk.feed.prefix(3)) { item in ActivityRow(item:item) }
                    if let date = desk.synced {
                        Text("Actualisé à \(date.formatted(date:.omitted,time:.standard))").font(.caption).foregroundStyle(.secondary)
                    }
                } else { EmptyEvents() }
            }.padding(.horizontal,Layout.margin).padding(.vertical,12)
        }.eventyPage("Vue d’ensemble")
        .refreshable { await desk.refresh() }
        .toolbar {
            ToolbarItem(placement:.topBarLeading) {
                Menu {
                    Button("Créer un événement",systemImage:"plus") { new = true }
                    Divider()
                    ForEach(desk.data.events) { e in
                        Button { desk.activeID = e.id } label: {
                            if desk.activeID == e.id { Label(e.name,systemImage:"checkmark") }
                            else { Text(e.name) }
                        }
                    }
                } label: { Label("Choisir un événement",systemImage:"calendar") }
            }
        }
        .sheet(isPresented:$new) { EventEditor(event:Event(),new:true) }
        .sheet(item:$edit) { EventEditor(event:$0,new:false) }
    }
    private func gauges(_ event:Event) -> some View {
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(spacing:10)) : AnyLayout(HStackLayout(spacing:10))
        let accepted = desk.count(.accepted)
        return layout {
            Button { desk.filter = .accepted; desk.tab = 2 } label: {
                Dial(label:"Acceptés",value:accepted,total:event.capacity,tint:.ice,symbol:"person.2.fill")
            }
            Button { desk.scansOnly = true; desk.tab = 4 } label: {
                Dial(label:"Entrées",value:desk.people.filter { $0.usedAt != nil }.count,total:accepted,tint:.mint,symbol:"qrcode")
            }
        }.buttonStyle(.plain)
    }
    private var decisions: some View {
        HStack(spacing:0) {
            ForEach([Status.pending,Status.declined,Status.revoked],id:\.self) { status in
                if status != .pending { Divider().frame(height:28) }
                Button {
                    desk.filter = status
                    desk.tab = 2
                } label: {
                    VStack(spacing:2) {
                        Text(desk.count(status),format:.number)
                            .font(.system(.headline,design:.rounded,weight:.bold)).monospacedDigit()
                            .foregroundStyle(desk.count(status)>0 ? status.color : Color.primary)
                        Text(status == .pending ? "En attente" : status == .declined ? "Refusés" : "Révoqués")
                            .font(.caption).foregroundStyle(.secondary)
                    }.frame(maxWidth:.infinity,minHeight:48).contentShape(Rectangle())
                }.buttonStyle(.plain)
            }
        }.padding(.vertical,6).panel(18)
    }
}

struct EventsView: View {
    @Environment(Desk.self) private var desk
    @State private var query = ""
    @State private var archived = false
    @State private var editor: Event?
    @State private var creating = false
    @State private var order = EventOrder.chronological
    private enum EventOrder: String, CaseIterable {
        case chronological = "Date croissante"
        case recent = "Date décroissante"
        case name = "Nom de A à Z"
    }
    private var rows: [Event] {
        let matches = desk.data.events.filter { e in
            e.archived == archived && (query.isEmpty || (e.name+" "+e.venue).localizedStandardContains(query))
        }
        switch order {
        case .chronological: return matches.sorted { $0.startsAt < $1.startsAt }
        case .recent: return matches.sorted { $0.startsAt > $1.startsAt }
        case .name: return matches.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        }
    }
    var body: some View {
        ScrollView {
            LazyVStack(alignment:.leading,spacing:Layout.gap) {
                SearchBar(query:$query,placeholder:"Nom ou lieu")
                Picker("État",selection:$archived) {
                    Text("Événements").tag(false)
                    Text("Archives").tag(true)
                }.pickerStyle(.segmented)
                let matches = rows
                if matches.isEmpty {
                    if desk.data.events.isEmpty { EmptyEvents() }
                    else { ContentUnavailableView("Aucun résultat",systemImage:"calendar") }
                }
                ForEach(matches) { e in
                    VStack(spacing:0) {
                        Button { desk.select(e.id) } label: {
                            EventHero(event:e,compact:true)
                        }.buttonStyle(.plain)
                            .accessibilityIdentifier("event-card-"+e.name)
                        HStack(spacing:10) {
                            let guests = desk.data.guests.filter { $0.eventId == e.id }
                            Label("\(guests.filter{$0.status == .accepted}.count) acceptés",systemImage:"person.2").foregroundStyle(Color.ice)
                            Label("\(guests.filter{$0.status == .pending}.count) en attente",systemImage:"clock").foregroundStyle(.orange)
                            Spacer(minLength:0)
                            Menu {
                                actions(for:e)
                            } label: {
                                Image(systemName:"ellipsis.circle").font(.title3).frame(width:44,height:48)
                            }.accessibilityLabel("Actions pour "+e.name)
                        }.font(.caption.weight(.medium)).padding(.leading,16).padding(.trailing,6)
                    }.panel()
                    .contextMenu {
                        actions(for:e)
                    } preview: {
                        EventHero(event:e,compact:true).frame(width:300).preferredColorScheme(.dark)
                    }
                }
            }.padding(.horizontal,Layout.margin).padding(.vertical,12)
        }.eventyPage("Événements").scrollDismissesKeyboard(.interactively)
        .refreshable { await desk.refresh() }
        .toolbar {
            ToolbarItem(placement:.topBarLeading) {
                Menu("Trier les événements",systemImage:"arrow.up.arrow.down") {
                    Picker("Trier par",selection:$order) {
                        ForEach(EventOrder.allCases,id:\.self) { Text($0.rawValue).tag($0) }
                    }
                }
            }
            ToolbarItem(placement:.topBarTrailing) {
                Button("Créer",systemImage:"plus") { creating = true; editor = Event() }
            }
        }
        .sheet(item:$editor) { EventEditor(event:$0,new:creating) }
    }

    @ViewBuilder private func actions(for event:Event) -> some View {
        Button("Ouvrir",systemImage:"calendar") { desk.select(event.id) }
        Button("Voir les invités",systemImage:"person.2") { desk.select(event.id,tab:2) }
        if event.canScan {
            Button("Scanner un billet",systemImage:"qrcode.viewfinder") { desk.select(event.id,tab:3) }
        }
        Divider()
        Button("Modifier",systemImage:"pencil") { creating = false; editor = event }
        Button("Dupliquer",systemImage:"plus.square.on.square") {
            creating = true
            editor = event.draftCopy()
        }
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
    var body: some View {
        @Bindable var model = desk
        ScrollView {
            LazyVStack(alignment:.leading,spacing:Layout.gap) {
                EventPicker()
                Picker("Activité",selection:$model.scansOnly) {
                    Text("Tout").tag(false)
                    Text("Scans").tag(true)
                }.pickerStyle(.segmented)
                let rows = desk.feed.filter { !desk.scansOnly || $0.action.hasPrefix("scan_") }
                if rows.isEmpty { ContentUnavailableView("Aucune activité",systemImage:"clock") }
                ForEach(rows) { item in
                    ActivityRow(item:item).padding(.horizontal,16).padding(.vertical,10).panel(16)
                }
            }.padding(.horizontal,Layout.margin).padding(.vertical,12)
        }.eventyPage("Activité").refreshable { await desk.refresh() }
    }
}
