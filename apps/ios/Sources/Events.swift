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
                VStack(alignment:.leading,spacing:8) {
                    Label("Conservation des fiches",systemImage:"bell.badge").font(.headline)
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

struct Home: View {
    @Environment(Desk.self) private var desk
    @Environment(\.dynamicTypeSize) private var type
    @State private var new = false
    @AppStorage("homeOrder") private var homeOrder = "Places,Site,Évolution"
    @State private var overviewOpen = false
    @State private var edit: Event?
    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:10) {
                if let e = desk.event {
                    if desk.demo { Label("Données fictives",systemImage:"theatermasks").font(.caption).foregroundStyle(.secondary) }
                    LivingHome(event:e) { edit=e }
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
                    if e.canScan {
                        Button { desk.evening = true; desk.tab = 3 } label: {
                            Label("Mode soirée",systemImage:"moon.stars.fill").font(.headline)
                                .frame(maxWidth:.infinity,minHeight:48).liquid(e.passInk.opacity(0.10))
                        }.buttonStyle(.plain)
                        if !desk.demo { LiveDoorButton(event:e).id(e.id) }
                    }
                    NavigationLink { Coordination(event:e).id(e.id) } label: {
                        HStack {
                            Label("Organisation et équipe",systemImage:"person.2.badge.gearshape")
                            Spacer()
                            Image(systemName:"chevron.right").font(.caption)
                        }.font(.subheadline.bold()).padding(16).panel()
                    }
                    CleanupReminders()
                    ForEach(homeOrder.components(separatedBy:","),id:\.self) { key in
                        switch key {
                        case "Site": InvitationSite(event:e) { edit=e }.id(e.id)
                        case "Évolution": Trend(people:desk.people).id(e.id)
                        default: overview(e)
                        }
                    }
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
                } else { EmptyEvents() }
            }.padding(.horizontal,Layout.margin).padding(.vertical,12)
        }.background { if let e = desk.event { AmbientCover(event:e).ignoresSafeArea() } }
        .navigationTitle(desk.demo ? "Accueil · Démo" : "Vue d’ensemble")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await desk.refresh() }
        .toolbar {
            ToolbarItem(placement:.topBarLeading) {
                Menu {
                    Button("Tous les événements",systemImage:"chart.bar") { overviewOpen = true }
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
        .sheet(isPresented:$overviewOpen) { Overview() }
        .sheet(isPresented:$new) { EventEditor(event:Event(),new:true) }
        .sheet(item:$edit) { EventEditor(event:$0,new:false) }
    }
    @ViewBuilder
    private func overview(_ event: Event) -> some View {
        let accepted = desk.people.filter { $0.status == .accepted }.reduce(0) { $0 + $1.seats }
        let entries = desk.people.filter { $0.usedAt != nil }.reduce(0) { $0 + $1.seats }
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
        quickActions(event)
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

    private func quickActions(_ event: Event) -> some View {
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        return layout {
            shortcut("Invités", "person.2") { desk.filter = nil; desk.tab = 2 }
            if event.canScan {
                shortcut("Scanner", "qrcode.viewfinder", prominent: true) { desk.tab = 3 }
            } else {
                shortcut("Modifier", "slider.horizontal.3", prominent: true) { edit = event }
            }
            shortcut("Activité", "waveform.path.ecg") { desk.scansOnly = false; desk.tab = 4 }
        }
    }

    private func shortcut(_ title: String, _ symbol: String, prominent: Bool = false,
                          action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: symbol).font(.body.weight(.medium))
                Text(title).font(.caption.weight(.semibold))
            }
            .foregroundStyle(prominent ? Color.ink : Color.ice)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(prominent ? Color.ice : Color.surface, in: RoundedRectangle(cornerRadius: 16))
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
    @State private var deleting = false
    @State private var error: String?
    var body: some View {
        NavigationStack {
            Form {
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
        }.eventyPage(desk.demo ? "Activité · Démo" : "Activité").refreshable { await desk.refresh() }
    }
}
