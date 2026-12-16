import SwiftUI
import CoreImage.CIFilterBuiltins
import MessageUI

extension Status {
    var color: Color {
        switch self {
        case .accepted: .mint
        case .pending: .orange
        case .declined, .revoked: .red
        }
    }
}

struct PeopleView: View {
    @Environment(Desk.self) private var desk
    @Binding var path: [UUID]
    @State private var query = ""
    @State private var add: Guest?
    @State private var review = false
    @State private var all = false
    @State private var selection = "Tous"
    @Environment(\.dynamicTypeSize) private var size
    private let flags = ["Tous","À envoyer","Envoi signalé","À accueillir","Entrés","Absents"]
    @State private var order = GuestOrder.recent
    private enum GuestOrder: String, CaseIterable {
        case recent = "Récents"
        case name = "Nom de A à Z"
        case status = "Statut"
    }
    private var rows: [Guest] {
        let sent: Set<UUID> = selection == "À envoyer" || selection == "Envoi signalé"
            ? Set(desk.messages.receipts.lazy.filter { $0.status == .sent }.compactMap(\.ticket)) : []
        let phoneQuery = query.normalizedPhone
        let status = desk.filter
        func included(_ guest:Guest) -> Bool {
            switch selection {
            case "À envoyer":
                guard let id = guest.ticketId else { return false }
                return guest.usedAt == nil && guest.status == .accepted && !sent.contains(id)
            case "Envoi signalé": return guest.ticketId.map { sent.contains($0) } ?? false
            case "À accueillir": return guest.status == .accepted && guest.remaining>0 && guest.ticketId != nil
            case "Entrés": return guest.usedAt != nil
            case "Absents": return guest.absent
            default: return true
            }
        }
        let list = (all ? desk.data.guests : desk.people).filter { g in
            included(g) && (status == nil || g.status == status) &&
            (query.isEmpty || g.name.localizedStandardContains(query) || g.badge.localizedStandardContains(query) || (!phoneQuery.isEmpty && g.phone.contains(phoneQuery)))
        }
        switch order {
        case .recent: return list.sorted { $0.submittedAt > $1.submittedAt }
        case .name: return list.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        case .status:
            return list.sorted { first, second in
                if first.status == second.status { return first.submittedAt > second.submittedAt }
                return (Status.allCases.firstIndex(of:first.status) ?? 0) < (Status.allCases.firstIndex(of:second.status) ?? 0)
            }
        }
    }
    var body: some View {
        ScrollView {
            LazyVStack(alignment:.leading,spacing:Layout.gap) {
                if desk.data.events.isEmpty { EmptyEvents() }
                else {
                    EventPicker(all:$all)
                    SearchBar(query:$query,placeholder:"Nom, téléphone ou badge")
                    let adaptive = size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment:.leading,spacing:10)) : AnyLayout(HStackLayout())
                    adaptive {
                        Menu {
                            Button("Tous les statuts") { desk.filter = nil }
                            ForEach(Status.allCases,id:\.self) { s in Button(s == .declined ? "Refus et absences" : s.label) { desk.filter = s } }
                        } label: { Label(desk.filter == .declined ? "Refus et absences" : desk.filter?.label ?? "Tous les statuts",systemImage:"line.3.horizontal.decrease") }
                        Spacer()
                        Menu {
                            Picker("Trier par",selection:$order) {
                                ForEach(GuestOrder.allCases,id:\.self) { Text($0.rawValue).tag($0) }
                            }
                        } label: { Label(order.rawValue,systemImage:"arrow.up.arrow.down") }
                    }.font(.subheadline.weight(.medium)).frame(minHeight:44).padding(.horizontal,4)
                    ScrollView(.horizontal) {
                        HStack {
                            ForEach(flags,id:\.self) { item in
                                Button(item) { selection = item }.buttonStyle(.bordered)
                                    .tint(item == selection ? Color.ice : .secondary)
                                    .accessibilityAddTraits(item == selection ? .isSelected : [])
                            }
                        }
                    }.scrollIndicators(.hidden)
                    let matches = rows
                    let eventNames = Dictionary(desk.data.events.map { ($0.id,$0.name) },uniquingKeysWith:{ first,_ in first })
                    let receipts = desk.messages.latestByTicket
                    adaptive {
                        Text("\(matches.count) fiches").font(.caption).foregroundStyle(.secondary)
                        Spacer()
                        ExportGuestsButton(guests:matches).font(.subheadline)
                    }.frame(minHeight:44)
                    if matches.isEmpty { ContentUnavailableView("Aucune fiche",systemImage:"person.2",description:Text("Modifiez les filtres ou ajoutez un invité.")) }
                    ForEach(matches) { guest in
                        NavigationLink(value:guest.id) {
                            GuestRow(guest:guest,eventName:all ? eventNames[guest.eventId] : nil,receipt:guest.ticketId.flatMap { receipts[$0] })
                        }.buttonStyle(.plain)
                        .contextMenu {
                            Button("Ouvrir la fiche",systemImage:"person.text.rectangle") { path = [guest.id] }
                            Button("Voir l’événement",systemImage:"calendar") { desk.select(guest.eventId) }
                            Button("Même statut",systemImage:"line.3.horizontal.decrease") {
                                query = ""
                                desk.filter = guest.status
                            }
                            Button("Scans de l’événement",systemImage:"clock") {
                                desk.scansOnly = true
                                desk.select(guest.eventId,tab:4)
                            }
                        } preview: {
                            GuestRow(guest:guest,eventName:eventNames[guest.eventId],receipt:guest.ticketId.flatMap { receipts[$0] })
                                .frame(width:300).preferredColorScheme(.dark)
                        }
                    }
                }
            }.padding(.horizontal,Layout.margin).padding(.vertical,12)
        }.eventyPage(desk.demo ? "Invités · Démo" : "Invités").scrollDismissesKeyboard(.interactively)
        .refreshable { await desk.refresh() }
        .navigationDestination(for:UUID.self) { GuestView(id:$0) }
        .toolbar {
            if let e = desk.event, !e.archived && !all {
                if desk.count(.pending) > 0 {
                    Button("Traiter les demandes", systemImage:"checklist") { review = true }
                }
                Button { add = Guest(eventId:e.id) } label: { Label("Ajouter",systemImage:"person.badge.plus") }
            }
        }.sheet(item:$add) { GuestEditor(guest:$0,new:true) }
        .sheet(isPresented:$review) {
            if let id = desk.activeID { GroupReview(eventID:id).id(id) }
        }
        .onChange(of:desk.tab) { if desk.tab != 2 { all = false; query = ""; selection = "Tous" } }
    }
}

private struct GuestRow: View {
    let guest: Guest
    let eventName: String?
    let receipt: MessageReceipt.Status?
    @Environment(\.dynamicTypeSize) private var type
    var body: some View {
        VStack(alignment:.leading,spacing:9) {
            if let eventName { Text(eventName).font(.caption).foregroundStyle(Color.ice) }
            let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment:.leading)) : AnyLayout(HStackLayout(spacing:12))
            layout {
                Text(guest.initials)
                    .font(.subheadline.bold()).foregroundStyle(guest.accent)
                    .frame(width:42,height:42).background(guest.accent.opacity(0.16),in:Circle()).accessibilityHidden(true)
                VStack(alignment:.leading,spacing:4) {
                    Text(guest.name).font(.headline)
                    if guest.companions > 0 { Text("Groupe de \(guest.seats)").font(.caption).foregroundStyle(Color.ice) }
                    Text(guest.phone).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }
                Spacer(minLength:0)
                Image(systemName:"chevron.right").font(.caption.bold()).foregroundStyle(.tertiary)
            }
            GuestBadge(guest:guest,live:false)
            if guest.ticketId != nil, guest.status == .accepted {
                Label(receipt?.rawValue ?? "Aucun SMS sur cet iPhone",systemImage:"message")
                    .font(.caption).foregroundStyle(receipt == .sent ? Color.mint : Color.secondary)
            }
            layout {
                Label(guest.outside==true ? "Sorti" : guest.arrived>0 && guest.remaining>0 ? "Entrée partielle" : guest.usedAt != nil ? "Entré" : guest.statusLabel,
                      systemImage:guest.ticketId == nil ? "person" : "ticket")
                    .foregroundStyle(guest.status.color)
                Spacer()
                Text(guest.submittedAt,format:.dateTime.day().month().year()).foregroundStyle(.secondary)
            }.font(.caption.weight(.medium))
        }.padding(16).panel(18).contentShape(Rectangle())
    }
}

struct GuestView: View {
    @Environment(Desk.self) private var desk
    @Environment(\.dismiss) private var dismiss
    let id: UUID
    @State private var edit: Guest?
    @State private var confirm: String?
    @Namespace private var ticketOrigin
    @State private var zoom: String?
    @AppStorage("portal") private var portal = Supabase.portalURL
    @State private var sms = false
    @AppStorage("echoMotion") private var echoMotion=1
    @Environment(\.accessibilityReduceMotion) private var echoReduced
    @State private var transfer = false
    @State private var closed = false
    private let actions = ["reissue":"Réaccepter et créer un nouveau billet","accepted":"Accepter et créer le billet","declined":"Refuser la demande",
                           "revoked":"Révoquer le billet","renew":"Remplacer le QR et invalider l’ancien",
                           "delete":"Supprimer la fiche et le billet"]
    var body: some View {
        if let g = desk.data.guests.first(where: { $0.id == id }),
           let e = desk.data.events.first(where: { $0.id == g.eventId }) {
            List {
                Section {
                    GuestHero(guest:g,event:e)
                        .listRowInsets(EdgeInsets()).listRowBackground(Color.clear).listRowSeparator(.hidden)
                }
                if !desk.demo && e.delegation==nil {
                    NavigationLink("Conserver avec son accord"){AuraDirectory(candidate:g)}
                }
                Section("Informations") {
                    if let email = g.email { Text(email).textSelection(.enabled) }
                    if g.companions > 0 {
                        LabeledContent("Places du groupe", value:String(g.seats))
                        if !desk.demo && e.delegation==nil && g.status == .accepted && !g.absent && g.usedAt==nil && e.published && !e.archived && e.endsAt > Date.now {
                            NavigationLink("Détacher un billet individuel"){DetachTicket(group:g)}
                        }
                    }
                    if let prompt = g.prompt, let answer = g.answer {
                        VStack(alignment:.leading,spacing:4) {
                            Text(prompt).font(.caption).foregroundStyle(.secondary)
                            Text(answer)
                        }
                    }
                    LabeledContent("Demande",value:g.submittedAt.eventyTime)
                    if let date = g.reviewedAt { LabeledContent("Décision",value:date.eventyTime) }
                    if let date = g.usedAt { LabeledContent("Entrée",value:date.eventyTime) }
                }
                if g.status == .pending && !e.archived {
                    Section("Décision") {
                        Button("Accepter et créer le billet") { confirm = "accepted" }.tint(.mint)
                        Button("Refuser",role:.destructive) { confirm = "declined" }
                    }
                }
                if let stamp = g.usedAt,g.remaining==0 {
                    Section("Billet souvenir") {
                        Keepsake(event:e,time:stamp).listRowInsets(EdgeInsets())
                        if let id=g.ticketId {Text("ÉDITION  ·  "+id.uuidString.prefix(8)).font(.caption.monospaced().bold())}
                        if !e.echo.dedication.clean.isEmpty {Text(e.echo.dedication).font(.system(.title3,design:.serif).italic())}
                    }
                }
                if g.status == .accepted {
                    if !closed && g.remaining > 0 && e.canScan {
                        ticket(g,event:e)
                    }
                    Section {
                        if g.usedAt == nil && !e.archived {
                            Button("Renouveler le billet") { confirm = "renew" }
                        }
                        Button("Révoquer le billet",role:.destructive) { confirm = "revoked" }
                    }
                }
                if g.status == .revoked && g.usedAt == nil && e.canScan {
                    Button("Réémettre un billet") { confirm = "reissue" }
                }
                if let tickets = g.previousTickets, !tickets.isEmpty {
                    Section("Anciens billets") {
                        ForEach(tickets) { ticket in
                            VStack(alignment:.leading,spacing:4) {
                                Text("Émis le " + ticket.issuedAt.eventyTime)
                                Text("Invalidé le " + ticket.revokedAt.eventyTime).foregroundStyle(.secondary)
                                if let date = ticket.usedAt { Text("Entrée le " + date.eventyTime) }
                            }.font(.subheadline)
                        }
                    }
                }
                let receipts = desk.messages.receipts.filter { $0.guest == g.id }
                if !receipts.isEmpty {
                    Section {
                        ForEach(receipts) { item in
                            LabeledContent(item.status.rawValue, value:item.date.eventyTime)
                        }
                        if desk.messages.saveFailed { Text("Historique non enregistré sur cet iPhone.").foregroundStyle(.orange) }
                    } header: { Text("SMS sur cet iPhone") }
                    footer: { Text("Messages ne confirme pas la réception. Seules les 500 dernières actions de cet iPhone sont conservées.") }
                }
                Section("Historique récent") {
                    ForEach(desk.data.activity.filter { item in
                        item.targetId == g.id || (g.ticketId != nil && item.targetId == g.ticketId) || (g.previousTickets?.contains { $0.id == item.targetId } == true)
                    }) { item in ActivityRow(item:item) }
                }
                Section {
                    DisclosureGroup("Identifiant interne") {
                        Text(g.id.uuidString).font(.caption.monospaced()).textSelection(.enabled)
                    }
                    if !e.archived { Button("Modifier la fiche") { edit = g } }
                    Button("Supprimer",role:.destructive) { confirm = "delete" }
                }
            }.disabled(desk.busy).navigationTitle("Fiche invité").navigationBarTitleDisplayMode(.inline)
            .confirmationDialog(g.name+" · "+e.name,isPresented:Binding(get:{confirm != nil},set:{if !$0 { confirm = nil }}),
                                titleVisibility:.visible,presenting:confirm) { op in
                Button(actions[op] ?? "Confirmer",role:op == "accepted" ? nil : .destructive) {
                    Task {
                        let saved = await desk.change {
                            if op == "delete" { try await desk.source.remove(event:g.eventId,guest:id) }
                            else { try await desk.source.decide(g,decision:op) }
                        }
                        if saved && op == "delete" { dismiss() }
                    }
                }
            }
            .animation(echoReduced || echoMotion==0 ? nil : .smooth(duration:0.36),value:g.ticketId)
            .task(id:e.endsAt) {
                closed = false
                while e.endsAt > .now {
                    do { try await Task.sleep(for:.seconds(min(3600,e.endsAt.timeIntervalSinceNow))) }
                    catch { return }
                }
                closed = true; zoom = nil; transfer = false
            }
            .sheet(item:$edit) { GuestEditor(guest:$0,new:false) }
            .sheet(isPresented:Binding(get:{zoom != nil},set:{if !$0 { zoom = nil }})) {
                if !desk.stale, let zoom, desk.source.token(for:g) == zoom, g.remaining > 0, g.status == .accepted, e.canScan {
                    TicketDisplay(name:g.name, event:e.name, token:zoom, seats:g.remaining, endsAt:e.endsAt, details:e.pass(for:g)).expand(ticketOrigin)
                } else {
                    ContentUnavailableView("Billet indisponible", systemImage:"ticket")
                }
            }
        } else { ContentUnavailableView("Fiche indisponible",systemImage:"person.slash") }
    }

    @ViewBuilder private func ticket(_ guest: Guest,event:Event) -> some View {
        Section("Billet personnel") {
            if desk.stale && !desk.demo {
                Label("Actualisez les données pour afficher et partager le billet.",systemImage:"wifi.exclamationmark")
                Button("Actualiser") { Task { await desk.refresh() } }
            } else if let code = desk.source.token(for:guest) {
                Button { zoom = code } label: {
                    AdmissionPass(event:event.pass(for:guest),name:guest.name,seats:guest.remaining,token:code,still:true)
                        .allowsHitTesting(false)
                }.buttonStyle(.plain).contentShape(Rectangle()).origin(ticketOrigin)
                 .listRowInsets(EdgeInsets()).listRowBackground(Color.clear).listRowSeparator(.hidden)
                 .transition(echoReduced || echoMotion==0 ? .opacity : .scale(scale:0.94).combined(with:.opacity))
                 .accessibilityLabel("Afficher le billet de "+guest.name+" et agrandir le QR")
            } else {
                Text("Le QR n’est pas enregistré sur cet iPhone. Renouvelez le billet pour remplacer le précédent.")
            }
        }
        if !desk.stale, let code = desk.source.token(for:guest) {
            Section {
                Button("Présenter le billet",systemImage:"ticket.fill") { zoom = code }
                if !desk.demo, let base = URL.portal(portal),
                   let url = URL(string:base.appending(path:"billet").absoluteString+"#"+code) {
                    Button("Ouvrir sur un autre téléphone",systemImage:"iphone.gen3.radiowaves.left.and.right") {
                        transfer = true
                    }.disabled(desk.stale)
                    .sheet(isPresented:$transfer) {
                        NavigationStack {
                            if !desk.stale, let current = desk.data.guests.first(where: { $0.id == id }),
                               current.status == .accepted, current.remaining > 0,
                               desk.source.token(for:current) == code,
                               let active = desk.data.events.first(where: { $0.id == current.eventId && $0.canScan }) {
                                TicketTransfer(url:url,guest:current.name,endsAt:active.endsAt)
                            } else {
                                ContentUnavailableView("Billet indisponible",systemImage:"ticket")
                            }
                        }
                    }
                    ShareLink(item:url) { Label("Partager le billet",systemImage:"square.and.arrow.up") }
                    CopyLinkButton(url:url, label:"Copier le lien du billet", personal:true)
                    Button("Envoyer le billet par SMS") {
                        desk.messages.record(.prepared, guest:guest.id,ticket:guest.ticketId)
                        sms = true
                    }.disabled(!MFMessageComposeViewController.canSendText())
                        .sheet(isPresented:$sms) { Composer(phone:guest.phone,url:url) { status in
                            desk.messages.record(status, guest:guest.id,ticket:guest.ticketId)
                            sms = false
                        }.ignoresSafeArea() }
                } else if !desk.demo {
                    Text("Ajoutez l’adresse du portail dans Réglages pour activer le partage.").font(.footnote)
                }
            }
        }
    }
}

struct QR: View {
    private static let context = CIContext()
    private static func filter(_ value: String) -> CIQRCodeGenerator {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(value.utf8)
        filter.correctionLevel = "M"
        return filter
    }
    let value: String
    var margin:CGFloat = 26
    var body: some View {
        let filter = Self.filter(value)
        if let image = filter.outputImage, let cg = Self.context.createCGImage(image,from:image.extent) {
            Image(decorative:cg,scale:1).interpolation(.none).resizable().scaledToFit()
                .padding(margin).background(.white,in:RoundedRectangle(cornerRadius:min(16,margin)))
        } else { Text("QR indisponible") }
    }
}

struct Composer: UIViewControllerRepresentable {
    let phone: String
    let url: URL
    let finish: (MessageReceipt.Status) -> Void
    func makeCoordinator() -> Coordinator { Coordinator(finish:finish) }
    func makeUIViewController(context:Context) -> MFMessageComposeViewController {
        let controller = MFMessageComposeViewController()
        controller.recipients = phone.isEmpty ? [] : [phone]
        let intro = UserDefaults.standard.string(forKey:"smsIntro")?.clean ?? ""
        controller.body = phone.isEmpty ? "Essai Eventy · Aucun billet valide" : (intro.isEmpty ? "Votre billet personnel Eventy" : intro) + "\n" + url.absoluteString
        controller.messageComposeDelegate = context.coordinator
        return controller
    }
    func updateUIViewController(_ controller:MFMessageComposeViewController,context:Context) {}
    @MainActor final class Coordinator: NSObject, @preconcurrency MFMessageComposeViewControllerDelegate {
        let finish: (MessageReceipt.Status) -> Void
        init(finish:@escaping (MessageReceipt.Status) -> Void) { self.finish = finish }
        func messageComposeViewController(_ controller:MFMessageComposeViewController,didFinishWith result:MessageComposeResult) {
            switch result {
            case .sent: finish(.sent)
            case .cancelled: finish(.cancelled)
            case .failed: finish(.failed)
            @unknown default: finish(.failed)
            }
        }
    }
}
