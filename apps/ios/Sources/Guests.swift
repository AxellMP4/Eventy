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
    @State private var order = GuestOrder.recent
    private enum GuestOrder: String, CaseIterable {
        case recent = "Récents"
        case name = "Nom de A à Z"
        case status = "Statut"
    }
    private var rows: [Guest] {
        let list = (all ? desk.data.guests : desk.people).filter { g in
            (desk.filter == nil || g.status == desk.filter) &&
            (query.isEmpty || g.name.localizedStandardContains(query) || g.phone.contains(query.normalizedPhone))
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
                    SearchBar(query:$query,placeholder:"Nom ou téléphone")
                    HStack {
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
                    let matches = rows
                    if matches.isEmpty { ContentUnavailableView("Aucune fiche",systemImage:"person.2",description:Text("Modifiez les filtres ou ajoutez un invité.")) }
                    ForEach(matches) { guest in
                        NavigationLink(value:guest.id) {
                            GuestRow(guest:guest,eventName:all ? desk.data.events.first { $0.id == guest.eventId }?.name : nil)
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
                            GuestRow(guest:guest,eventName:desk.data.events.first { $0.id == guest.eventId }?.name)
                                .frame(width:300).preferredColorScheme(.dark)
                        }
                    }
                }
            }.padding(.horizontal,Layout.margin).padding(.vertical,12)
        }.eventyPage("Invités").scrollDismissesKeyboard(.interactively)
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
        .onChange(of:desk.tab) { if desk.tab != 2 { all = false; query = "" } }
    }
}

private struct GuestRow: View {
    let guest: Guest
    let eventName: String?
    var body: some View {
        VStack(alignment:.leading,spacing:9) {
            if let eventName { Text(eventName).font(.caption).foregroundStyle(Color.ice) }
            HStack(spacing:12) {
                Text(String(guest.firstName.prefix(1))+String(guest.lastName.prefix(1)))
                    .font(.subheadline.bold()).foregroundStyle(Color.ice)
                    .frame(width:42,height:42).background(Color.ice.opacity(0.1),in:Circle()).accessibilityHidden(true)
                VStack(alignment:.leading,spacing:4) {
                    Text(guest.name).font(.headline)
                    if guest.companions > 0 { Text("Groupe de \(guest.seats)").font(.caption).foregroundStyle(Color.ice) }
                    Text(guest.phone).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }
                Spacer(minLength:0)
                Image(systemName:"chevron.right").font(.caption.bold()).foregroundStyle(.tertiary)
            }
            HStack {
                Label(guest.usedAt != nil ? "Entré" : guest.statusLabel,
                      systemImage:guest.ticketId == nil ? "person" : "ticket")
                    .foregroundStyle(guest.status.color)
                Spacer()
                Text(guest.submittedAt,format:.dateTime.day().month().year()).foregroundStyle(.secondary)
            }.font(.caption.weight(.medium))
        }.padding(16).panel(18).contentShape(Rectangle())
    }
}

struct GuestEditor: View {
    @Environment(Desk.self) private var desk
    @Environment(\.dismiss) private var dismiss
    @State var guest: Guest
    let new: Bool
    @State private var error: String?
    var body: some View {
        NavigationStack {
            Form {
                Section(desk.data.events.first { $0.id == guest.eventId }?.name ?? "") {
                    TextField("Prénom",text:$guest.firstName)
                    TextField("Nom",text:$guest.lastName)
                    TextField("Téléphone",text:$guest.phone).keyboardType(.phonePad)
                }
                if new { Text("L’ajout crée une demande en attente. L’acceptation reste séparée.").font(.footnote) }
                if let error { Text(error).foregroundStyle(.orange) }
            }.navigationTitle(new ? "Ajouter un invité" : "Modifier la fiche")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement:.confirmationAction) {
                    Button("Enregistrer") {
                        guest.firstName = guest.firstName.clean
                        guest.lastName = guest.lastName.clean
                        guest.phone = guest.phone.normalizedPhone
                        guard (1...64).contains(guest.firstName.count), (1...64).contains(guest.lastName.count),
                              guest.phone.range(of:"^[+][1-9][0-9]{7,14}$",options:.regularExpression) != nil
                        else { error = "Vérifiez le nom et le numéro avec indicatif."; return }
                        Task {
                            if await desk.change({ try await desk.source.save(guest,new:new) }) {
                                desk.filter = nil
                                dismiss()
                            } else { error = desk.message; desk.message = nil }
                        }
                    }.disabled(desk.busy)
                }
            }
        }.interactiveDismissDisabled(desk.busy)
    }
}

struct GuestView: View {
    @Environment(Desk.self) private var desk
    @Environment(\.dismiss) private var dismiss
    let id: UUID
    @State private var edit: Guest?
    @State private var confirm: String?
    @State private var zoom: String?
    @AppStorage("portal") private var portal = Supabase.portalURL
    @State private var sms = false
    private let actions = ["reissue":"Réaccepter et créer un nouveau billet","accepted":"Accepter et créer le billet","declined":"Refuser la demande",
                           "revoked":"Révoquer le billet","renew":"Remplacer le QR et invalider l’ancien",
                           "delete":"Supprimer la fiche et le billet"]
    var body: some View {
        if let g = desk.data.guests.first(where: { $0.id == id }),
           let e = desk.data.events.first(where: { $0.id == g.eventId }) {
            List {
                Section(e.name) {
                    Text(g.name).font(.title2.bold())
                    Text(g.statusLabel).foregroundStyle(g.status.color)
                    Text(g.phone)
                    if let email = g.email { Text(email).textSelection(.enabled) }
                    if g.companions > 0 { LabeledContent("Places du groupe", value:String(g.seats)) }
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
                if g.status == .accepted {
                    if g.usedAt == nil && e.canScan { ticket(g) }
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
                        item.targetId == g.id || (g.ticketId != nil && item.targetId == g.ticketId) || g.previousTickets?.contains(where: { $0.id == item.targetId }) == true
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
            .sheet(item:$edit) { GuestEditor(guest:$0,new:false) }
            .sheet(isPresented:Binding(get:{zoom != nil},set:{if !$0 { zoom = nil }})) {
                if let zoom, desk.source.token(for:g) == zoom, g.usedAt == nil, g.status == .accepted, e.canScan {
                    TicketDisplay(name:g.name, event:e.name, token:zoom)
                } else {
                    ContentUnavailableView("Billet indisponible", systemImage:"ticket")
                }
            }
        } else { ContentUnavailableView("Fiche indisponible",systemImage:"person.slash") }
    }

    @ViewBuilder private func ticket(_ guest: Guest) -> some View {
        Section("Billet personnel") {
            if let code = desk.source.token(for:guest) {
                Button { zoom = code } label: {
                    QR(value:code).frame(maxWidth:220).frame(maxWidth:.infinity)
                }.accessibilityLabel("Agrandir le QR")
                if !desk.demo, let base = URL.portal(portal),
                   let url = URL(string:base.appending(path:"billet").absoluteString+"#"+code) {
                    ShareLink(item:url) { Label("Partager le billet",systemImage:"square.and.arrow.up") }
                    CopyLinkButton(url:url, label:"Copier le lien du billet", personal:true)
                    Button("Préparer un SMS") {
                        desk.messages.record(.prepared, guest:guest.id)
                        sms = true
                    }.disabled(!MFMessageComposeViewController.canSendText())
                        .sheet(isPresented:$sms) { Composer(phone:guest.phone,url:url) { status in
                            desk.messages.record(status, guest:guest.id)
                            sms = false
                        }.ignoresSafeArea() }
                } else if !desk.demo {
                    Text("Ajoutez l’adresse du portail dans Réglages pour activer le partage.").font(.footnote)
                }
            } else {
                Text("Le QR n’est pas enregistré sur cet iPhone. Renouvelez le billet pour remplacer le précédent.")
            }
        }
    }
}

struct QR: View {
    private static func filter(_ value: String) -> CIQRCodeGenerator {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(value.utf8)
        filter.correctionLevel = "M"
        return filter
    }
    let value: String
    var body: some View {
        let filter = Self.filter(value)
        if let image = filter.outputImage, let cg = CIContext().createCGImage(image,from:image.extent) {
            Image(decorative:cg,scale:1).interpolation(.none).resizable().scaledToFit()
                .padding(26).background(.white,in:RoundedRectangle(cornerRadius:16))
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
        controller.recipients = [phone]
        controller.body = "Votre billet personnel Eventy : "+url.absoluteString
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
