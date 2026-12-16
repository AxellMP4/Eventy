import AppIntents

enum EventyPortal {
    static let cloudflare = "https://eventy.axellmp4.workers.dev"
    static let vercel = "https://eventy-aura.vercel.app"
    static let netlify = "https://eventy-axellmp4.netlify.app"
}

struct AuraScannerIntent:AppIntent {
    static var title:LocalizedStringResource {"Ouvrir le scanner Eventy"}
    static var openAppWhenRun:Bool {true}
    @MainActor func perform()async throws -> some IntentResult {
        #if !ISLAND
        ShortcutInbox.shared.pending = .scan
        #endif
        return .result()
    }
}
#if !ISLAND
struct AuraActivityIntent:AppIntent {
    static var title:LocalizedStringResource {"Consulter les entrées"}
    static var openAppWhenRun:Bool {true}
    @MainActor func perform()async throws -> some IntentResult {
        ShortcutInbox.shared.pending = .activity
        return .result()
    }
}
struct AuraShortcuts:AppShortcutsProvider {
    static var appShortcuts:[AppShortcut] {
        AppShortcut(intent:AuraScannerIntent(),phrases:["Ouvrir le scanner \(.applicationName)"],shortTitle:"Scanner",systemImageName:"qrcode.viewfinder")
        AppShortcut(intent:AuraActivityIntent(),phrases:["Voir les entrées \(.applicationName)"],shortTitle:"Activité",systemImageName:"waveform.path.ecg")
    }
}
#endif
