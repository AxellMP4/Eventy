import SwiftUI

struct TicketDisplay: View {
    let name: String
    let event: String
    let token: String
    var seats = 1
    var endsAt: Date?
    var details: Event?
    var report: ((Bool) -> Void)? = nil
    @Environment(\.verticalSizeClass) private var vertical
    @State private var zoomed = false
    @State private var boostID = UUID()
    @Environment(\.scenePhase) private var phase
    @Environment(\.dismiss) private var dismiss
    @AppStorage("haptics") private var haptics = true
    @State private var previousBrightness: CGFloat?
    @State private var restoreAt: Date?

    var body: some View {
        ScrollView {
        VStack(spacing: 12) {
            if vertical != .compact && !zoomed && details != nil {
                if let details {
                    TimelineView(.periodic(from:.now,by:60)){ clock in
                        HStack{
                            if clock.date<details.startsAt {
                                Text("Ouverture");Text(details.startsAt,style:.relative)
                            } else if clock.date<details.endsAt {Label("Jour J · Présentez le QR",systemImage:"ticket.fill")}
                            else {Text("Événement terminé")}
                        }.font(.subheadline.bold()).monospacedDigit().padding(12).liquid()
                    }
                }
            }
            if !zoomed, let details {
                DesignedTicket(event:details, name:name, seats:seats, token:token) { zoomed = true }
                if !details.echo.surprise.clean.isEmpty {EchoScratch(message:details.echo.surprise)}
            } else {
                if !zoomed {
                    Label("Billet personnel",systemImage:"ticket.fill")
                        .font(.subheadline.bold()).foregroundStyle(Color.ice)
                    Text(name).font(.title2.bold()).accessibilityAddTraits(.isHeader)
                    Text(event).foregroundStyle(.secondary)
                    if let endsAt { Text("Fin le " + endsAt.eventyTime).font(.footnote).foregroundStyle(.secondary) }
                    if seats > 1 { Label("Groupe de \(seats) personnes · Entrée ensemble",systemImage:"person.2.fill").font(.headline) }
                }
                Button { zoomed.toggle() } label: {
                    QR(value:token).frame(maxWidth:zoomed ? .infinity : 340)
                }.buttonStyle(.plain)
                 .accessibilityLabel(zoomed ? "Réduire le billet" : "Agrandir le billet")
            }
            Button(zoomed ? "Retour au billet" : "Agrandir le QR",systemImage:zoomed ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right") { zoomed.toggle() }
            Button {
                if previousBrightness != nil { restore() }
                else {
                    previousBrightness = UIScreen.main.brightness
                    UIScreen.main.brightness = 1
                    boostID = UUID()
                    restoreAt = .now.addingTimeInterval(60)
                }
            } label: {
                Label(previousBrightness == nil ? "Augmenter la luminosité" : "Rétablir la luminosité", systemImage:"sun.max")
            }.buttonStyle(.bordered)
            if let restoreAt {
                HStack {
                    Text("Luminosité rétablie dans")
                    Text(restoreAt,style:.timer).monospacedDigit().fixedSize()
                }.font(.footnote).foregroundStyle(.secondary)
            }
            Button("Fermer") { dismiss() }
        }
        .padding(.horizontal,14).padding(.vertical,vertical == .compact ? 6 : 24).frame(maxWidth:vertical == .compact ? 680 : 760).frame(maxWidth:.infinity).multilineTextAlignment(.center)
        }
        .presentationDetents([.fraction(0.74),.large])
        .presentationContentInteraction(.scrolls)
        .presentationDragIndicator(.visible)
        .presentationBackground { Color.ink.overlay { if let details { AmbientCover(event:details) } } }
        .task(id:previousBrightness != nil) {
            guard previousBrightness != nil else { return }
            do { try await Task.sleep(for:.seconds(60)) } catch { return }
            restore()
        }
        .opacity(phase == .active ? 1 : 0)
        .accessibilityHidden(phase != .active)
        .onChange(of:phase) { if phase != .active { restore() } }
        .onDisappear { restore() }
        .sensoryFeedback(.selection,trigger:previousBrightness != nil) { _,_ in haptics && phase == .active }
    }

    private func restore() {
        guard let value = previousBrightness else { return }
        let raised = UIScreen.main.brightness >= 0.97
        let cycle = boostID
        UIScreen.main.brightness = value
        if let report {
            Task { @MainActor in
                try? await Task.sleep(for:.milliseconds(800))
                if cycle == boostID { report(raised && abs(UIScreen.main.brightness - value) < 0.04) }
            }
        }
        previousBrightness = nil
        restoreAt = nil
    }
}

struct TicketTransfer: View {
    let url:URL
    let guest:String
    let endsAt:Date
    @Environment(\.scenePhase) private var phase
    @Environment(\.dismiss) private var dismiss
    @State private var until = Date.now.addingTimeInterval(60)

    var body: some View {
        ScrollView {
            VStack(spacing:18) {
                Text(guest).font(.title2.bold())
                Text("Utilisez l’appareil photo du téléphone de l’invité pour ouvrir le billet.")
                TimelineView(.periodic(from:.now, by:1)) { context in
                    if context.date >= endsAt {
                        Text("Événement terminé")
                    } else if phase == .active && context.date < until {
                        QR(value:url.absoluteString).frame(maxWidth:380)
                            .accessibilityLabel("Lien personnel à scanner avec l’appareil photo de l’invité")
                        Text("Masquage dans \(Int(ceil(min(endsAt,until).timeIntervalSince(context.date)))) s").monospacedDigit()
                        Button("Masquer maintenant",systemImage:"eye.slash") { until = .distantPast }.frame(minHeight:44)
                    } else {
                        Button("Afficher le lien pendant une minute") { until = .now.addingTimeInterval(60) }
                            .buttonStyle(.borderedProminent)
                    }
                }
                Text("Ce QR ouvre le billet sans enregistrer d’entrée. Montrez-le uniquement à l’invité. Le lien reste utilisable après le masquage.")
                    .font(.footnote).foregroundStyle(.secondary)
            }.padding(24).multilineTextAlignment(.center)
        }
        .navigationTitle("Transférer le billet").navigationBarTitleDisplayMode(.inline)
        .toolbar { Button("Fermer") { dismiss() } }
        .onChange(of:phase) { if phase != .active { until = .distantPast } }
    }
}
