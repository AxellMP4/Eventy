import SwiftUI


struct SiteEditor: View {
    @Binding var event: Event
    var body: some View {
        Form {
            Section("Couverture") {
                NavigationLink { CoverStudio(event:$event) } label: {
                    VStack(alignment:.leading,spacing:10) {
                        EventHero(event:event,compact:true,preview:true)
                        Label("72 illustrations ou ma photo",systemImage:"photo.stack").foregroundStyle(Color.ice)
                    }
                }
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
    }

    private func field(_ label: String, _ value: Binding<String>, limit: Int) -> some View {
        VStack(alignment:.leading) {
            TextField(label,text:value,axis:.vertical).lineLimit(1...7)
            let count = value.wrappedValue.unicodeScalars.count
            Text("\(count) / \(limit)").font(.caption).foregroundStyle(count > limit ? Color.orange : .secondary)
        }
    }
}
