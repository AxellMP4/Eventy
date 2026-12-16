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

private struct CleanupReminders: View {
    @Environment(Desk.self) private var desk

    var body: some View {
        TimelineView(.periodic(from:.now, by:60)) { context in
            let reminders = desk.data.cleanupEvents(at:context.date)
            if !reminders.isEmpty {
                DisclosureGroup {
                    VStack(alignment:.leading,spacing:8) {
                        Text("Suppression manuelle prévue 30 jours après la fin. L’archivage conserve les fiches.")
                            .font(.footnote).foregroundStyle(.secondary)
                        ForEach(reminders) { event in
                            Button {
                                desk.select(event.id,tab:2)
                            } label: {
                                HStack {
                                    VStack(alignment:.leading,spacing:4) {
                                        Text(event.name).font(.subheadline.bold()).foregroundStyle(.white)
                                        Text(event.cleanupAt <= context.date ? "Échéance atteinte le " + event.cleanupDate : "À nettoyer le " + event.cleanupDate)
                                            .font(.caption.bold()).foregroundStyle(event.cleanupAt <= context.date ? Color.orange : Color.ice)
                                    }
                                    Spacer()
                                    Image(systemName:"chevron.right").accessibilityHidden(true)
                                }.frame(minHeight:44).contentShape(Rectangle())
                            }.accessibilityHint("Voir les fiches de cet événement")
                        }
                    }
                } label: {
                    Label("Fiches à nettoyer (\(reminders.count))", systemImage:"bell.badge")
                        .foregroundStyle(reminders.contains { $0.cleanupAt <= context.date } ? Color.orange : .ice)
                }.padding(16).panel()
            }
        }
    }
}

private struct RetentionAction: View {
    @Environment(Desk.self) private var desk
    let event:Event
    @State private var number = 0
    @State private var asking = false
    @State private var outcome: String?
    var body: some View {
        let total = desk.data.guests.filter { $0.eventId == event.id }.count
        if total > 0 {
            Button("Supprimer les fiches échues (\(total))",role:.destructive) {
                number = total; asking = true
            }.disabled(desk.busy || desk.stale)
            .confirmationDialog("Effacer les \(number) fiches de \(event.name) ?",isPresented:$asking,titleVisibility:.visible) {
                Button("Effacer les fiches et billets",role:.destructive) {
                    Task {
                        let ok = await desk.change { try await desk.source.clearExpired(event.id,count:number) }
                        outcome = ok ? "Nettoyage effectué." : desk.message
                        if !ok { desk.message = nil }
                    }
                }
            } message: { Text("Les coordonnées, billets et actions associées seront définitivement supprimés. L’événement reste disponible.") }
        }
        if let outcome { Text(outcome).font(.footnote) }
    }
}

enum HomeArea: String, CaseIterable, Identifiable {
    // Conserver les clés des anciennes cartes pour reprendre l’ordre enregistré.
    case invitations = "Site", planning = "Organisation", dashboard = "Places", report = "Évolution"

    var id: String { rawValue }
    static var defaultOrder: String { allCases.map(\.rawValue).joined(separator: ",") }
    static func ordered(_ storage: String) -> [Self] {
        let saved = storage.components(separatedBy: ",").compactMap(Self.init(rawValue:))
        var result: [Self] = []
        for area in saved + allCases where !result.contains(area) { result.append(area) }
        return result
    }

    var title: String {
        switch self {
        case .invitations: "Invitations"
        case .planning: "Organisation"
        case .dashboard: "Tableau de bord"
        case .report: "Bilan"
        }
    }

    var symbol: String {
        switch self {
        case .invitations: "envelope.open.fill"
        case .planning: "checklist"
        case .dashboard: "square.grid.2x2.fill"
        case .report: "chart.xyaxis.line"
        }
    }

    var color: Color {
        switch self {
        case .invitations: .ice
        case .planning: Color(red: 1, green: 0.79, blue: 0.58)
        case .dashboard: Color(red: 0.80, green: 0.72, blue: 1)
        case .report: Color(red: 0.97, green: 0.68, blue: 0.77)
        }
    }
}

struct Home: View {
    @Environment(Desk.self) private var desk
    @Environment(\.dynamicTypeSize) private var type
    @State private var new = false
    @AppStorage("echoMinimal") private var minimal = false
    @State private var overviewOpen = false
    @State private var edit: Event?

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                if let event = desk.event {
                    let wide = proxy.size.width >= 760 && !type.isAccessibilitySize && !minimal
                    let tight = !wide && proxy.size.height < 750 && !type.isAccessibilitySize
                    let layout = wide
                        ? AnyLayout(HStackLayout(alignment: .top, spacing: 26))
                        : AnyLayout(VStackLayout(spacing: tight ? 12 : 16))
                    layout {
                        LivingHome(event: event, tight: tight) { edit = event }
                            .frame(maxWidth: .infinity)
                            .contextMenu {
                                Button("Modifier l’événement", systemImage: "pencil") { edit = event }
                                Button("Demandes en attente", systemImage: "person.2") {
                                    desk.filter = .pending
                                    desk.tab = 2
                                }
                                Button("Derniers scans", systemImage: "clock") {
                                    desk.scansOnly = true
                                    desk.tab = 4
                                }
                            }
                        if minimal {
                            Button { minimal = false } label: {
                                Label("Afficher les espaces",systemImage:"rectangle.grid.2x2")
                                    .padding().liquid().contentShape(Capsule())
                            }.buttonStyle(AuraPress())
                        } else { HomeSpaces(event: event, tight: tight).id(event.id).frame(maxWidth:.infinity) }
                    }
                    .frame(maxWidth: 1160)
                    .padding(.horizontal, Layout.margin).padding(.top, tight ? 8 : 12).padding(.bottom, 28)
                    .frame(maxWidth: .infinity)
                } else { EmptyEvents().frame(minHeight: proxy.size.height) }
            }
            .coordinateSpace(name:"home.scroll")
            .refreshable { await desk.refresh() }
        }
        .background { if let e = desk.event { AmbientCover(event:e).ignoresSafeArea() } }
        .navigationTitle(desk.demo ? "Accueil · Démo" : "Accueil")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement:.topBarLeading) {
                Menu {
                    Button("Tous les événements",systemImage:"chart.bar") { overviewOpen = true }
                    Button("Créer un événement",systemImage:"plus") { new = true }
                    Divider()
                    ForEach(desk.data.events) { e in
                        Button { desk.select(e.id) } label: {
                            if desk.activeID == e.id { Label(e.name,systemImage:"checkmark") }
                            else { Text(e.name) }
                        }
                    }
                } label: { Label("Choisir un événement",systemImage:"calendar") }
            }
        }
        .sheet(isPresented:$overviewOpen) { Overview() }
        .sheet(isPresented:$new) { EventEditor(event:Event(),new:true) }
        .sheet(item:$edit) { EventEditor(event:$0,new:false) }
    }
}

private struct HomeSpaces: View {
    @Environment(Desk.self) private var desk
    @Environment(\.dynamicTypeSize) private var type
    @AppStorage("homeOrder") private var order = HomeArea.defaultOrder
    let event: Event
    let tight: Bool

    var body: some View {
        let guests = desk.people
        let seats = guests.lazy.filter { $0.status == .accepted }.reduce(0) { $0 + $1.seats }
        let entries = guests.lazy.filter { $0.usedAt != nil }.reduce(0) { $0 + $1.arrived }
        let count = type >= .xxLarge ? 1 : 2
        VStack(alignment: .leading, spacing: 12) {
            ViewThatFits(in: .horizontal) {
                HStack { heading; Spacer(); evening }
                VStack(alignment: .leading) { heading; evening }
            }
            let areas = HomeArea.ordered(order)
            ForEach(Array(stride(from:0, to:areas.count, by:count)),id:\.self) { start in
                HStack(alignment:.top,spacing:12) {
                    ForEach(areas[start..<min(start+count,areas.count)]) { area in
                        tile(area,seats:seats,entries:entries)
                    }
                }.fixedSize(horizontal:false,vertical:true)
            }
            if let capacity=event.capacity,capacity>0,seats>=capacity {
                EchoStars(color:event.passInk)
            }
            CleanupReminders()
        }
    }

    private func tile(_ area: HomeArea,seats:Int,entries:Int)->some View {
        NavigationLink {
            HomeDetail(area: area)
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Image(systemName: area.symbol)
                        .font(.headline).dynamicTypeSize(...DynamicTypeSize.xxLarge).foregroundStyle(area.color)
                        .frame(width: 36, height: 36)
                        .background(area.color.opacity(0.13), in: Circle())
                    Spacer()
                    Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.secondary)
                }.accessibilityHidden(true).padding(.bottom, tight ? 4 : 8)
                Text(area.title).font(.subheadline.bold()).fixedSize(horizontal:false,vertical:true)
                Text(subtitle(area, seats: seats, entries: entries))
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            }
            .frame(maxWidth: .infinity, minHeight: tight ? 82 : 86, maxHeight:.infinity, alignment: .topLeading)
            .padding(.horizontal,14).padding(.vertical,tight ? 10 : 14).panel(21).contentShape(Rectangle())
            .accessibilityElement(children: .combine)
        }.buttonStyle(AuraPress())
        .accessibilityIdentifier("home."+area.rawValue)
    }

    private var heading: some View {
        Text("Espaces").font(.title2.bold()).fixedSize(horizontal: true, vertical: false)
            .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder private var evening: some View {
        if event.canScan {
            Button {
                desk.evening = true
                desk.tab = 3
            } label: {
                Label("Mode soirée", systemImage: "moon.stars.fill")
                    .font(.subheadline.bold()).padding(.horizontal, 15).frame(minHeight: 44)
                    .liquid(event.passInk.opacity(0.12)).contentShape(Capsule())
            }.buttonStyle(AuraPress())
        }
    }

    private func subtitle(_ area: HomeArea, seats: Int, entries: Int) -> String {
        switch area {
        case .invitations: event.canScan && !desk.demo ? "Lien et QR code" : "Site et invités"
        case .planning: event.delegation == nil ? "Équipe et budget" : "Tâches et direct"
        case .dashboard: event.capacity.map { "\(seats) / \($0) places" } ?? (seats == 1 ? "1 place" : "\(seats) places")
        case .report: entries == 1 ? "1 entrée" : "\(entries) entrées"
        }
    }
}

private struct HomeDetail: View {
    @Environment(Desk.self) private var desk
    @Environment(\.dynamicTypeSize) private var type
    @State private var edit: Event?
    @State private var guest: Guest?
    let area: HomeArea

    var body: some View {
        Group {
            if let event = desk.event {
                if area == .planning {
                    organization(event)
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            Text(event.name).font(.title2.bold()).accessibilityAddTraits(.isHeader)
                            switch area {
                            case .invitations:
                                InvitationSite(event: event) { edit = event }
                                Button("Ajouter un invité", systemImage: "person.badge.plus") {
                                    guest = Guest(eventId: event.id)
                                }.buttonStyle(.borderedProminent).controlSize(.large)
                                if event.delegation == nil {
                                    NavigationLink("Liste d’attente") { Coordination(event: event, initial: "Attente") }
                                        .frame(minHeight: 44)
                                }
                            case .dashboard:
                                overview(event)
                                if event.canScan && !desk.demo { LiveDoorButton(event: event) }
                                AuraHome(event: event)
                            case .report:
                                Trend(people: desk.people)
                                report
                            case .planning: EmptyView()
                            }
                        }
                        .frame(maxWidth: 760, alignment: .leading)
                        .padding(Layout.margin).frame(maxWidth: .infinity)
                    }
                    .background { AmbientCover(event: event).ignoresSafeArea() }
                }
            } else { EmptyEvents() }
        }
        .navigationTitle(area.title).navigationBarTitleDisplayMode(.inline)
        .refreshable { await desk.refresh() }
        .sheet(item: $edit) { EventEditor(event: $0, new: false) }
        .sheet(item: $guest) { GuestEditor(guest: $0, new: true) }
    }

    private func organization(_ event: Event) -> some View {
        List {
            Section(event.name) {
                NavigationLink { Coordination(event: event, initial: "Préparation") } label: {
                    Label("Tâches et budget", systemImage: "checklist")
                }
                if event.delegation == nil {
                    NavigationLink { Coordination(event: event, initial: "Tables") } label: {
                        Label("Plan de table", systemImage: "chair")
                    }
                    NavigationLink { CrewView(event: event) } label: {
                        Label("Accès de l’équipe", systemImage: "person.2.badge.gearshape")
                    }
                }
                if !desk.demo && (event.delegation == nil || event.delegation == "editor") {
                    NavigationLink { EclipseDesk(event: event) } label: {
                        Label("Régie Éclipse", systemImage: "square.3.layers.3d")
                    }
                }
            }
            if event.delegation==nil {
                Section("Écho") {
                    if !desk.demo {
                        NavigationLink("File et transferts"){EchoDecisions(event:event).id(event.id)}
                    }
                    NavigationLink("Créer une série"){EchoSeries(event:event).id(event.id)}
                    NavigationLink("Partage des dépenses"){EchoLedger(event:event).id(event.id)}
                    NavigationLink("Répétition"){EchoRehearsal(event:event).id(event.id)}
                    NavigationLink("Services et confidentialité"){EchoServices()}
                }
            }
            Section("Pendant l’événement") {
                NavigationLink { Coordination(event: event) } label: {
                    Label("Direct", systemImage: "dot.radiowaves.left.and.right")
                }
                NavigationLink { Coordination(event: event, initial: "Invités") } label: {
                    Label("Sondages et contributions", systemImage: "bubble.left.and.bubble.right")
                }
                NavigationLink { AuraHub(event: event) } label: {
                    Label("Espaces et passeports", systemImage: "sparkles.rectangle.stack")
                }
            }
        }
    }

    @ViewBuilder private var report: some View {
        HStack {
            Text("\(desk.people.count) demandes")
            Spacer()
            Text("\(desk.people.filter { $0.ticketId != nil }.count) billets")
        }.font(.caption).foregroundStyle(.secondary)
        HStack {
            Text("Activité récente").font(.headline)
            Spacer()
            Button("Tout voir") { desk.scansOnly = false; desk.tab = 4 }.font(.subheadline)
        }.padding(.top,6)
        if desk.feed.isEmpty { Text("Aucune activité pour le moment.").foregroundStyle(.secondary) }
        ForEach(desk.feed.prefix(3)) { item in ActivityRow(item:item) }
        if let date = desk.synced {
            Text("Actualisé à \(date.formatted(date:.omitted,time:.standard))").font(.caption).foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private func overview(_ event: Event) -> some View {
        let accepted = desk.people.filter { $0.status == .accepted }.reduce(0) { $0 + $1.seats }
        let entries = desk.people.filter { $0.usedAt != nil }.reduce(0) { $0 + $1.arrived }
        let layout = type.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(spacing: 16))

        Button {
            desk.filter = .accepted
            desk.tab = 2
        } label: {
            layout {
                CapacityRing(accepted: accepted, capacity: event.capacity).id(event.id)
                VStack(alignment: .leading, spacing: 6) {
                    Text(accepted == 1 ? "1 invité accepté" : "\(accepted) invités acceptés")
                        .font(.headline)
                    if let capacity = event.capacity {
                        let free = max(0, capacity - accepted)
                        Text(free == 1 ? "1 place libre sur \(capacity)" : "\(free) places libres sur \(capacity)")
                            .font(.subheadline).foregroundStyle(.secondary)
                    } else {
                        Text("Sans limite de places").font(.subheadline).foregroundStyle(.secondary)
                    }
                    Label(event.open ? "Demandes ouvertes" : "Demandes fermées",
                          systemImage: event.open ? "envelope.open" : "lock")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(event.open ? Color.mint : Color.secondary)
                }
                if !type.isAccessibilitySize {
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.tertiary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16).padding(.vertical, 12).panel()
        }
        .buttonStyle(.plain)
        .accessibilityHint("Voir les invités acceptés")
        .contextMenu {
            Button("Invités acceptés", systemImage: "person.2") { desk.filter = .accepted; desk.tab = 2 }
            Button("Modifier la capacité", systemImage: "slider.horizontal.3") { edit = event }
        }

        // Les entrées comptent les billets contrôlés, indépendamment de la capacité.
        counters(entries: entries)
    }

    private func counters(entries: Int) -> some View {
        let columns = type.isAccessibilitySize ? 1 : type > .large ? 2 : 4
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: columns), spacing: 4) {
            counter("Entrées", entries, "arrow.down.left", .mint) {
                desk.scansOnly = true
                desk.tab = 4
            }
            ForEach([Status.pending, .declined, .revoked], id: \.self) { status in
                let label = status == .pending ? "En attente" : status == .declined ? "Refus / abs." : "Révoqués"
                let symbol = status == .pending ? "clock" : status == .declined ? "xmark" : "nosign"
                counter(label, desk.count(status), symbol, status.color) {
                    desk.filter = status
                    desk.tab = 2
                }
            }
        }
        .padding(.vertical, 5).panel(16)
    }

    private func counter(_ title: String, _ count: Int, _ symbol: String, _ tint: Color,
                         action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                HStack(spacing: 4) {
                    Image(systemName: symbol).font(.caption).accessibilityHidden(true)
                    Text(count, format: .number).font(.headline.monospacedDigit())
                }.foregroundStyle(count > 0 ? tint : Color.secondary)
                Text(title).font(.caption).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, minHeight: 46).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }

}

struct EventsView: View {
    @AppStorage("portal") private var portal = Supabase.portalURL
    @Environment(Desk.self) private var desk
    @State private var query = ""
    @State private var archived = false
    @State private var period = "Tous"
    private struct Editing: Identifiable {
        let event: Event
        let new: Bool
        var id: UUID { event.id }
    }
    @State private var editor: Editing?
    @State private var order = EventOrder.chronological
    private enum EventOrder: String, CaseIterable {
        case chronological = "Date croissante"
        case recent = "Date décroissante"
        case name = "Nom de A à Z"
    }
    private var rows: [Event] {
        let matches = desk.data.events.filter { e in
            e.archived == archived && (archived || period == "Tous" || e.state == period) && (query.isEmpty || (e.name+" "+e.venue).localizedStandardContains(query))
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
                if !archived {
                    ScrollView(.horizontal) {
                        HStack {
                            ForEach(["Tous","Brouillon","À venir","En cours","Terminé"],id:\.self) { state in
                                Button(state) { period = state }.buttonStyle(.bordered)
                                    .tint(period == state ? Color.ice : .secondary)
                                    .accessibilityAddTraits(period == state ? .isSelected : [])
                            }
                        }
                    }.scrollIndicators(.hidden)
                }
                let matches = rows
                if matches.isEmpty {
                    if desk.data.events.isEmpty { EmptyEvents() }
                    else { ContentUnavailableView("Aucun résultat",systemImage:"calendar") }
                }
                ForEach(matches) { e in
                    VStack(spacing:0) {
                        Button { desk.select(e.id) } label: {
                            if archived { Keepsake(event:e) }
                            else { EventHero(event:e,compact:true,embedded:true) }
                        }.buttonStyle(.plain)
                            .accessibilityIdentifier("event-card-"+e.name)
                        HStack(spacing:10) {
                            let guests = desk.data.guests.filter { $0.eventId == e.id }
                            Label("\(guests.filter{$0.status == .accepted}.reduce(0) { $0 + $1.seats }) acceptés",systemImage:"person.2").foregroundStyle(Color.ice)
                            Label("\(guests.filter{$0.status == .pending}.count) en attente",systemImage:"clock").foregroundStyle(.orange)
                            Spacer(minLength:0)
                            Menu {
                                actions(for:e)
                            } label: {
                                Image(systemName:"ellipsis.circle").font(.title3).frame(width:44,height:48)
                            }.accessibilityLabel("Actions pour "+e.name)
                        }.font(.caption.weight(.medium)).padding(.leading,16).padding(.trailing,6)
                    }.background(Color.surface)
                    .clipShape(RoundedRectangle(cornerRadius:22,style:.continuous))
                    .contextMenu {
                        actions(for:e)
                    } preview: {
                        EventHero(event:e,compact:true).frame(width:300).preferredColorScheme(.dark)
                    }
                }
            }.padding(.horizontal,Layout.margin).padding(.vertical,12)
        }.eventyPage(desk.demo ? "Événements · Démo" : "Événements").scrollDismissesKeyboard(.interactively)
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
                Button("Créer",systemImage:"plus") { editor = Editing(event:Event(),new:true) }
            }
        }
        .sheet(item:$editor) { EventEditor(event:$0.event,new:$0.new) }
    }

    @ViewBuilder private func actions(for event:Event) -> some View {
        if !desk.demo, let url = event.invitationURL(portal: portal) {
            CopyLinkButton(url: url, label: "Copier le lien du site")
            ShareLink(item: url) { Label("Partager le site", systemImage: "square.and.arrow.up") }
            Link("Ouvrir le site", destination: url)
        }
        Button("Ouvrir",systemImage:"calendar") { desk.select(event.id) }
        Button("Voir les invités",systemImage:"person.2") { desk.select(event.id,tab:2) }
        if event.canScan {
            Button("Scanner un billet",systemImage:"qrcode.viewfinder") { desk.select(event.id,tab:3) }
        }
        Divider()
        Button("Modifier",systemImage:"pencil") { editor = Editing(event:event,new:false) }
        Button("Dupliquer",systemImage:"plus.square.on.square") {
            editor = Editing(event:event.draftCopy(),new:true)
        }
    }
}

struct EventEditor: View {
    @Environment(Desk.self) private var desk
    @Environment(\.dismiss) private var dismiss
    @State var event: Event
    let new: Bool
    @State private var choice:Occasion?
    @State private var deleting = false
    @State private var error: String?
    var body: some View {
        NavigationStack {
            Form {
                if new {
                    Menu("Partir d’un modèle",systemImage:"wand.and.stars") {
                        ForEach(Occasion.allCases,id:\.self) { item in Button(item.rawValue){choice=item} }
                    }.confirmationDialog("Remplacer le style, le programme, la capacité et le formulaire du brouillon ?",isPresented:Binding(get:{choice != nil},set:{if !$0 {choice=nil}}),titleVisibility:.visible) {
                        if let choice { Button("Appliquer · "+choice.rawValue){choice.apply(to:&event)} }
                    }
                }
                Section {
                    NavigationLink { CoverStudio(event:$event) } label: {
                        VStack(alignment:.leading,spacing:8) {
                            EventHero(event:event,compact:true,preview:true)
                            Label("Choisir la couverture",systemImage:"photo.stack").font(.subheadline.bold()).foregroundStyle(Color.ice)
                        }
                    }.accessibilityIdentifier("cover-editor")
                }.listRowBackground(Color.clear).listRowInsets(EdgeInsets())
                Section {
                    NavigationLink { EventStudio(event:$event) } label: {
                        Label("Studio de l’événement",systemImage:"paintpalette.fill").foregroundStyle(Color.ice)
                    }
                    NavigationLink { TicketStudio(event:$event) } label: {
                        Label("Personnaliser le billet",systemImage:"ticket.fill")
                        Spacer()
                        Text(event.ticketTheme.name).font(.caption).foregroundStyle(.secondary)
                    }
                }
                Section("Informations") {
                    TextField("Nom de l’événement",text:$event.name)
                    TextField("Lieu",text:$event.venue)
                        .onChange(of:event.venue) { event.mapPin = "" }
                    DatePicker("Début",selection:$event.startsAt)
                    DatePicker("Fin",selection:$event.endsAt)
                    TextField("Capacité facultative",value:$event.capacity,format:.number).keyboardType(.numberPad)
                }
                Section("Site des invités") {
                    NavigationLink("Personnaliser le site et le formulaire") { SiteEditor(event: $event) }
                    Text("Chaque événement a son propre lien. Retrouvez-le sur l’accueil après publication. Seuls les invités que vous acceptez reçoivent un billet.").font(.footnote).foregroundStyle(.secondary)
                    Toggle("Publier l’événement",isOn:$event.published)
                    Toggle("Ouvrir les demandes",isOn:$event.registrationOpen).disabled(!event.published)
                    Toggle("Date limite personnalisée",isOn:Binding(get:{event.deadline != nil},set:{event.deadline = $0 ? event.startsAt : nil}))
                    if event.deadline != nil {
                        DatePicker("Clôture",selection:Binding(get:{event.deadline ?? event.startsAt},set:{event.deadline = $0}))
                    } else { Text("Clôture au début de l’événement.").font(.caption) }
                }.disabled(event.archived)
                Section("Conservation des fiches") {
                    if !new, let saved = desk.data.events.first(where: { $0.id == event.id }), saved.cleanupAt <= .now {
                        RetentionAction(event:saved)
                    }
                    Label("Échéance le " + event.cleanupDate,systemImage:"calendar.badge.clock")
                    Text("Suppression manuelle 30 jours après la fin. Un rappel apparaît sur l’accueil une semaine avant cette date, y compris pour les archives.").font(.footnote).foregroundStyle(.secondary)
                }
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
        if let look=event.look,((try? JSONEncoder().encode(look).count) ?? 200000)>192000 {
            error="Identité trop lourde. Retirez la police ou réduisez une image.";return
        }
        guard event.program.unicodeScalars.count <= 1600 else { error = "Programme limité à 1 600 caractères."; return }
        event.name = event.name.clean
        event.venue = event.venue.clean
        guard (1...100).contains(event.name.count), (1...200).contains(event.venue.count),
              event.endsAt > event.startsAt, (event.deadline ?? event.startsAt) <= event.endsAt,
              (event.capacity ?? 1) > 0 else { error = "Vérifiez le nom, le lieu, les horaires et la capacité."; return }
        guard event.intro.unicodeScalars.count <= 1200, event.practical.unicodeScalars.count <= 800,
              event.question.unicodeScalars.count <= 140 else {
            error = "Le texte du site dépasse la limite indiquée dans la personnalisation."
            return
        }
        if event.archived { event.published = false }
        if !event.published { event.registrationOpen = false }
        Task {
            if await desk.change({
                let id = try await desk.source.save(event,new:new)
                desk.select(id, tab: new && !event.published ? desk.tab : 0)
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
                if let name=item.guest {Text(name).font(.caption).foregroundStyle(.secondary)} else if let id = item.targetId, let g = desk.data.guests.first(where: { $0.id == id || $0.ticketId == id }) {
                    Text(g.name).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            Text(item.createdAt,format:.relative(presentation:.named)).font(.caption).foregroundStyle(.secondary)
        }.padding(.vertical,4)
    }
}
