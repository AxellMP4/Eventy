import SwiftUI

struct TicketDisplay: View {
    let name: String
    let event: String
    let token: String
    var seats = 1
    var report: ((Bool) -> Void)? = nil
    @State private var zoomed = false
    @State private var boostID = UUID()
    @Environment(\.scenePhase) private var phase
    @Environment(\.dismiss) private var dismiss
    @AppStorage("haptics") private var haptics = true
    @State private var previousBrightness: CGFloat?

    var body: some View {
        ScrollView {
        VStack(spacing: 20) {
            if !zoomed {
                Text(name).font(.title2.bold())
                Text(event)
                if seats > 1 { Label("Groupe de \(seats) personnes · Entrée ensemble",systemImage:"person.2.fill").font(.headline) }
            }
            Button { zoomed.toggle() } label: {
                QR(value:token).frame(maxWidth:zoomed ? .infinity : 340)
            }.buttonStyle(.plain)
             .accessibilityLabel(zoomed ? "Réduire le billet" : "Agrandir le billet")
            Button(zoomed ? "Taille normale" : "Plein écran",systemImage:zoomed ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right") { zoomed.toggle() }
            Button {
                if previousBrightness != nil { restore() }
                else {
                    previousBrightness = UIScreen.main.brightness
                    UIScreen.main.brightness = 1
                    boostID = UUID()
                }
            } label: {
                Label(previousBrightness == nil ? "Augmenter la luminosité" : "Rétablir la luminosité", systemImage:"sun.max")
            }.buttonStyle(.bordered)
            if previousBrightness != nil {
                Text("Retour automatique à la luminosité précédente après une minute.").font(.footnote).foregroundStyle(.secondary)
            }
            Button("Fermer") { dismiss() }
        }
        .padding().multilineTextAlignment(.center)
        }
        .task(id:previousBrightness != nil) {
            guard previousBrightness != nil else { return }
            do { try await Task.sleep(for:.seconds(60)) } catch { return }
            restore()
        }
        .opacity(phase == .active ? 1 : 0)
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
    }
}

struct TicketTransfer: View {
    let url:URL
    let guest:String
    @Environment(\.scenePhase) private var phase
    @Environment(\.dismiss) private var dismiss
    @State private var until = Date.now.addingTimeInterval(60)

    var body: some View {
        ScrollView {
            VStack(spacing:18) {
                Text(guest).font(.title2.bold())
                Text("Utilisez l’appareil photo du téléphone de l’invité pour ouvrir le billet.")
                TimelineView(.periodic(from:.now, by:1)) { context in
                    if phase == .active && context.date < until {
                        QR(value:url.absoluteString).frame(maxWidth:380)
                            .accessibilityLabel("Lien personnel à scanner avec l’appareil photo de l’invité")
                        Text("Masquage dans \(Int(ceil(until.timeIntervalSince(context.date)))) s").monospacedDigit()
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
