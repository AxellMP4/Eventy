import SwiftUI

extension Event {
    func invitationURL(portal: String) -> URL? {
        guard canScan else { return nil }
        return URL.portal(portal)?.appending(path: "i").appending(path: slug.uuidString.lowercased())
    }
}

struct InvitationSite: View {
    @Environment(Desk.self) private var desk
    @Environment(\.dynamicTypeSize) private var size
    @AppStorage("portal") private var portal = Supabase.portalURL
    @State private var health:String?
    @State private var showCode = false
    let event: Event
    let edit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Site des invités", systemImage: "globe").font(.headline)
                Spacer()
                Text(event.canScan ? (desk.demo ? "Démo" : health ?? "Publié") : event.state)
                    .font(.caption.bold()).foregroundStyle(health=="Disponible" ? Color.mint : Color.secondary)
            }
            if event.canScan, desk.demo {
                Text("En démonstration, aucun lien n’est envoyé sur Internet.").font(.footnote).foregroundStyle(.secondary)
                Button("Personnaliser le site", action: edit)
            } else if let url = event.invitationURL(portal: portal) {
                Button("Vérifier le portail",systemImage:"waveform.path.ecg") {
                    Task {
                        guard let root=URL.portal(portal) else{return}
                        health="Vérification…"
                        var request=URLRequest(url:root.appending(path:"api/disponibilite"))
                        request.timeoutInterval=6
                        request.cachePolicy = .reloadIgnoringLocalCacheData
                        do {
                            let (data,response)=try await URLSession.shared.data(for:request)
                            guard root == URL.portal(portal) else{return}
                            let status=try JSONSerialization.jsonObject(with:data) as? [String:Any]
                            health = (response as? HTTPURLResponse)?.statusCode == 200 && status?["service"] as? String == "eventy" && status?["ready"] as? Bool == true ? "Disponible":"Non confirmé"
                        } catch {health="Non confirmé"}
                    }
                }.font(.caption).disabled(health=="Vérification…").onChange(of:portal){health=nil}
                Link(destination: url) {
                    HStack {
                        Text(url.absoluteString).font(.footnote).multilineTextAlignment(.leading)
                        Spacer(minLength: 4)
                        Image(systemName: "arrow.up.right.square")
                    }.frame(minHeight: 44)
                }.accessibilityLabel("Ouvrir le site de " + event.name)
                let layout = size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout(spacing: 12))
                layout {
                    CopyLinkButton(url: url, label: "Copier le lien")
                    Spacer(minLength: 0)
                    ShareLink(item: url, subject: Text(event.name)) {
                        Label("Partager", systemImage: "square.and.arrow.up").frame(minHeight: 44)
                    }
                    Button { showCode = true } label: {
                        Image(systemName: "qrcode").font(.title2).frame(width: 44,height: 44)
                    }.accessibilityLabel("Afficher le QR d’inscription")
                }.font(.subheadline.bold())
                .sheet(isPresented: $showCode) {
                    NavigationStack {
                        ScrollView {
                            VStack(spacing: 18) {
                                Text(event.name).font(.title.bold())
                                QR(value: url.absoluteString).frame(maxWidth: 330)
                                    .accessibilityLabel("Lien du site des invités")
                                Text("Scannez pour ouvrir l’invitation. Ce QR ne permet pas d’entrer.")
                                CopyLinkButton(url: url, label: "Copier le lien")
                            }.multilineTextAlignment(.center).padding(24)
                        }.navigationTitle("Site des invités").navigationBarTitleDisplayMode(.inline)
                            .toolbar { Button("Fermer") { showCode = false } }
                    }
                }
                if !event.open {
                    Button("Demandes fermées · Modifier", action: edit).font(.footnote)
                } else {
                    Button("Voir les demandes en attente (\(desk.count(.pending)))") {
                        desk.filter = .pending
                        desk.tab = 2
                    }.font(.footnote)
                }
            } else if event.canScan {
                Button("Rétablir l’adresse du portail Eventy") { portal = Supabase.portalURL }
            } else {
                Text(event.archived || event.endsAt <= .now
                     ? "Cette page est indisponible. Vérifiez les dates et l’archivage."
                     : "Votre lien est réservé. Publiez le site et ouvrez les demandes pour recevoir des inscriptions.")
                    .font(.footnote).foregroundStyle(.secondary)
                Button("Configurer le site", action: edit).frame(minHeight: 44)
            }
        }.padding(.horizontal,16).padding(.vertical,14).panel(18)
    }
}
