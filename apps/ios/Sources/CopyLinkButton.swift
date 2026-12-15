import SwiftUI
import UniformTypeIdentifiers

struct CopyLinkButton: View {
    let url: URL
    let label: String
    var personal = false
    @State private var copied = false
    @AppStorage("haptics") private var haptics = true

    var body: some View {
        Button(copied ? "Lien copié" : label, systemImage: copied ? "checkmark" : "doc.on.doc") {
            var options: [UIPasteboard.OptionsKey: Any] = [:]
            if personal {
                options = [.localOnly: true, .expirationDate: Date.now.addingTimeInterval(120)]
            }
            UIPasteboard.general.setItems([[UTType.plainText.identifier: url.absoluteString]], options: options)
            copied = true
        }
        .frame(minWidth: 44, minHeight: 44)
        .sensoryFeedback(.success, trigger: copied) { _, value in value && haptics }
        .task(id: copied) {
            guard copied else { return }
            do { try await Task.sleep(for: .seconds(2)) } catch { return }
            copied = false
        }
        .onChange(of: url) { copied = false }
    }
}
