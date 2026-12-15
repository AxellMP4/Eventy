import SwiftUI

struct TicketDisplay: View {
    let name: String
    let event: String
    let token: String
    var report: ((Bool) -> Void)? = nil
    @State private var zoomed = false
    @State private var boostID = UUID()
    @Environment(\.scenePhase) private var phase
    @Environment(\.dismiss) private var dismiss
    @AppStorage("haptics") private var haptics = true
    @State private var previousBrightness: CGFloat?

    var body: some View {
        VStack(spacing: 20) {
            if !zoomed {
                Text(name).font(.title2.bold())
                Text(event)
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
            Button("Fermer") { dismiss() }
        }
        .padding()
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
