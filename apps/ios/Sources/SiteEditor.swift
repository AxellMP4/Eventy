import SwiftUI
import PhotosUI

struct SiteEditor: View {
    @Binding var event: Event
    @State private var photo: PhotosPickerItem?
    @State private var problem: String?
    @State private var loading = false
    var body: some View {
        Form {
            Section("Couverture") {
                EventHero(event: event, compact: true)
                PhotosPicker(selection: $photo, matching: .images) {
                    Label("Choisir une photo", systemImage: "photo")
                }
                if loading { ProgressView("Préparation…") }
                if !event.cover.isEmpty {
                    Button("Rétablir le paysage",role:.destructive) { photo = nil; event.cover = "" }
                }
                if let problem { Text(problem).foregroundStyle(.orange) }
                Text("La couverture sera visible par toute personne disposant du lien.").font(.footnote)
            }
            Section("Présentation") {
                field("Mot d’accueil", $event.intro, limit: 1200)
                field("Accès, horaires, tenue…", $event.practical, limit: 800)
            }
            Section("Formulaire") {
                Toggle("Proposer une réponse d’absence",isOn:$event.rsvp)
                Toggle("Proposer l’e-mail facultatif",isOn:$event.askEmail)
                field("Question facultative", $event.question, limit: 140)
                Stepper("Accompagnants par invité · \(event.maxExtra)", value:$event.maxExtra,in:0...10)
                Text("À zéro, l’invité vient seul. Un groupe reçoit un seul QR et entre ensemble. Chaque membre occupe une place.").font(.footnote)
            }
            Text("Revenez à l’événement et enregistrez pour appliquer les changements.")
        }.navigationTitle("Site des invités").navigationBarTitleDisplayMode(.inline)
        .task(id:photo) {
            guard let photo else { return }
            loading = true
            problem = nil
            defer { loading = false }
            do {
                guard let data = try await photo.loadTransferable(type: Data.self),
                      let image = UIImage(data:data),
                      let thumb = await image.byPreparingThumbnail(ofSize:CGSize(width:960,height:960))
                else { throw Failure("Image illisible.") }
                try Task.checkCancellation()
                for quality in [0.8,0.6,0.42,0.28] {
                    if let jpeg = thumb.jpegData(compressionQuality: quality), jpeg.count <= 120000 {
                        event.cover = jpeg.base64EncodedString()
                        return
                    }
                }
                problem = "Essayez une photo moins détaillée."
            } catch { if !Task.isCancelled { problem = "Photo indisponible. Réessayez." } }
        }
    }

    private func field(_ label: String, _ value: Binding<String>, limit: Int) -> some View {
        VStack(alignment:.leading) {
            TextField(label,text:value,axis:.vertical).lineLimit(1...7)
            let count = value.wrappedValue.unicodeScalars.count
            Text("\(count) / \(limit)").font(.caption).foregroundStyle(count > limit ? Color.orange : .secondary)
        }
    }
}
