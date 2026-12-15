import SwiftUI
import UniformTypeIdentifiers

struct GuestExport: FileDocument {
    static var readableContentTypes: [UTType] { [.commaSeparatedText] }
    private var data: Data
    init(configuration:ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration:WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents:data) }

    init(guests:[Guest], events:[Event], receipts:[MessageReceipt], contacts:Bool) {
        let names = Dictionary(uniqueKeysWithValues:events.map { ($0.id,$0.name) })
        let latest = Dictionary(grouping:receipts.compactMap { receipt in
            receipt.ticket.map { ($0,receipt.status.rawValue) }
        },by: { $0.0 })
        func quote(_ field:String) -> String {
            var text = field.replacingOccurrences(of:"\n",with:" ").replacingOccurrences(of:"\r",with:" ").replacingOccurrences(of:"\t",with:" ").clean
            if let start = text.first, "=+-@＝＋－＠".contains(start) { text = "'" + text }
            return "\"" + text.replacingOccurrences(of:"\"",with:"\"\"") + "\""
        }
        let optional = contacts ? ["Téléphone","E-mail"] : []
        var rows = [["Événement","Prénom","Nom","Statut","Badge","Places","Demande","Billet","Entrée","Dernier SMS sur cet iPhone"] + optional]
        for guest in guests {
            let last = guest.ticketId.flatMap { latest[$0]?.first?.1 } ?? ""
            let fields = [names[guest.eventId] ?? "",guest.firstName,guest.lastName,guest.statusLabel,guest.badge,String(guest.seats),guest.submittedAt.eventyTime,guest.ticketId == nil ? "Non" : "Oui",guest.usedAt?.eventyTime ?? "",last]
            rows.append(fields + (contacts ? [guest.phone,guest.email ?? ""] : []))
        }
        let csv = rows.map { $0.map(quote).joined(separator:";") }.joined(separator:"\r\n")
        data = Data(("\u{FEFF}" + csv + "\r\n").utf8)
    }
}

struct ExportGuestsButton: View {
    @Environment(Desk.self) private var desk
    let guests: [Guest]
    @State private var choices = false
    @State private var exporting = false
    @State private var document: GuestExport?
    var body: some View {
        Button("Exporter en CSV",systemImage:"square.and.arrow.up") { choices = true }
            .disabled(guests.isEmpty)
            .confirmationDialog("Exporter la sélection visible (\(guests.count))",isPresented:$choices,titleVisibility:.visible) {
                Button("Sans téléphone ni e-mail") { prepare(false) }
                Button("Inclure les coordonnées") { prepare(true) }
            } message: { Text("Le fichier contient les noms et badges privés. Aucun lien ou QR de billet n’est exporté.") }
            .fileExporter(isPresented:$exporting,document:document,contentType:.commaSeparatedText,defaultFilename:"Eventy-invites") { result in
                if case .failure = result { desk.message = "Impossible d’enregistrer le fichier." }
                document = nil
            }
            .onChange(of:exporting) { if !exporting { document = nil } }
    }
    private func prepare(_ contacts:Bool) {
        document = GuestExport(guests:guests,events:desk.data.events,receipts:desk.messages.receipts,contacts:contacts)
        exporting = true
    }
}

struct MessageSettings: View {
    @AppStorage("smsIntro") private var smsIntro = ""
    var body: some View {
        Form {
            Section("Texte avant le lien") {
                TextField("Votre billet personnel Eventy",text:$smsIntro,axis:.vertical)
                    .lineLimit(2...5).onChange(of:smsIntro) { smsIntro = String(smsIntro.prefix(220)) }
                Button("Rétablir le texte par défaut") { smsIntro = "" }
            }
            Section("Aperçu") {
                Text((smsIntro.clean.isEmpty ? "Votre billet personnel Eventy" : smsIntro.clean) + "\n[lien personnel du billet]")
                Text("Le lien est ajouté automatiquement. Vous confirmez chaque envoi dans Messages.").font(.footnote).foregroundStyle(.secondary)
            }
        }.navigationTitle("SMS des billets")
    }
}
