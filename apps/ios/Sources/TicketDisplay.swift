import SwiftUI

struct TicketDisplay: View {
    let name: String
    let event: String
    let token: String
    @Environment(\.scenePhase) private var phase
    @Environment(\.dismiss) private var dismiss
    @AppStorage("haptics") private var haptics = true
    @State private var previousBrightness: CGFloat?

    var body: some View {
        VStack(spacing: 20) {
            Text(name).font(.title2.bold())
            Text(event)
            QR(value:token).frame(maxWidth:440)
            Button {
                if previousBrightness != nil { restore() }
                else {
                    previousBrightness = UIScreen.main.brightness
                    UIScreen.main.brightness = 1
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
        UIScreen.main.brightness = value
        previousBrightness = nil
    }
}
