import SwiftUI
import LocalAuthentication

@MainActor
enum DeviceLock {
    static func verify() async -> Bool {
        let context = LAContext()
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication,error:nil) else { return false }
        return (try? await context.evaluatePolicy(.deviceOwnerAuthentication,localizedReason:"Accéder aux événements et aux coordonnées des invités.")) == true
    }
}

struct LockSettings: View {
    @AppStorage("deviceLock") private var enabled = false
    @State private var verifying = false
    @State private var failed = false
    var body: some View {
        Section("Confidentialité") {
            Button(enabled ? "Désactiver le verrouillage" : "Activer Face ID ou le code") {
                verifying = true
                Task {
                    let granted = await DeviceLock.verify()
                    if granted { enabled.toggle() }
                    failed = !granted
                    verifying = false
                }
            }.disabled(verifying)
            if failed { Text("Authentification annulée ou indisponible.").foregroundStyle(.orange) }
            Text("Le verrouillage ferme les fiches à la mise en arrière-plan. Enregistrez vos modifications avant de quitter Eventy.").font(.footnote)
        }
    }
}
