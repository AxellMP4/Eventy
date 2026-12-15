import SwiftUI
import MessageUI
import AVFoundation
import VisionKit

// Rehearsal has no connection to the attendee list or the production entry API.
struct FieldTests: View {
    private static let sample = "EVENTY-ESSAI-V1"
    private static let portal = URL(string:Supabase.portalURL + "/essai")!
    private static let report = URL.applicationSupportDirectory.appending(path:"field-test-v1.json")
    @State private var results = (try? JSONDecoder().decode([String:String].self,from:Data(contentsOf:report))) ?? [:]
    @State private var journal = MessageHistory(localOnly:false,rehearsal:true)
    @State private var sampleID = UUID()
    @State private var showingSMS = false
    @State private var showingTicket = false
    @State private var showingCamera = false
    @State private var authenticating = false
    @State private var testing = false
    @State private var used = false
    @State private var note: String?
    @Environment(\.scenePhase) private var phase
    @AppStorage("scanSounds") private var sounds = false

    var body: some View {
        List {
            Section {
                Label("Essais sans invité réel", systemImage:"checkmark.shield").font(.headline)
                Text("Aucun billet n’est créé ou utilisé. Les résultats restent sur cet iPhone.").font(.footnote)
            }
            Section("Messages") {
                Button("Ouvrir un SMS sans destinataire") {
                    sampleID = UUID()
                    journal.record(.prepared, guest:sampleID)
                    showingSMS = true
                }.disabled(!MFMessageComposeViewController.canSendText())
                Text(MFMessageComposeViewController.canSendText() ? "Touchez Annuler puis supprimez le brouillon. Ne saisissez aucun destinataire." : "Messages est indisponible sur cet appareil.").font(.footnote)
                result("Messages")
                result("Historique")
                ForEach(journal.receipts.prefix(2)) { receipt in
                    LabeledContent(receipt.status.rawValue, value:receipt.date.eventyTime).font(.caption)
                }
            }
            Section("Écran et confidentialité") {
                Button("Essayer la luminosité du billet") { showingTicket = true }
                Text("Augmentez la luminosité, puis fermez le billet. Eventy vérifie que le niveau initial est rétabli.").font(.footnote)
                result("Luminosité")
                Button("Essayer Face ID ou le code") {
                    authenticating = true
                    Task {
                        let ok = await DeviceLock.verify()
                        save("Authentification",ok ? "Validée" : "Annulée ou indisponible")
                        authenticating = false
                    }
                }.disabled(authenticating)
                result("Authentification")
                Text("Cet essai ne modifie pas le verrouillage. Pour l’activer, ouvrez Réglages puis Confidentialité.").font(.footnote)
            }
            Section("Lecture sur deux écrans") {
                ShareLink(item:Self.portal) { Label("Partager la page d’essai", systemImage:"square.and.arrow.up") }
                Text("Ouvrez la page sur un autre écran. Scannez le code deux fois pour comparer les retours. Le contrôle utilise une requête réseau sans données personnelles.").font(.footnote)
                if showingCamera && phase == .active {
                    Camera(read:read,failed:{ showingCamera = false; note = "Caméra indisponible." })
                        .frame(height:230).clipShape(RoundedRectangle(cornerRadius:16))
                    Button("Fermer la caméra") { showingCamera = false }
                } else {
                    Button(used ? "Relire le QR d’essai" : "Scanner le QR d’essai") {
                        Task {
                            let permitted = await AVCaptureDevice.requestAccess(for:.video)
                            if permitted && DataScannerViewController.isSupported && DataScannerViewController.isAvailable {
                                note = nil; showingCamera = true
                            } else { note = "Vérifiez l’autorisation de la caméra dans Réglages." }
                        }
                    }.disabled(testing)
                }
                if testing { ProgressView("Mesure du délai…") }
                if let note { Text(note).font(.footnote) }
                result("Première lecture")
                result("Doublon")
                result("Hors ligne")
                result("Reprise")
                Button("Recommencer les lectures") {
                    used = false; note = nil; showingCamera = false
                    for key in ["Première lecture","Doublon","Hors ligne","Reprise"] { results.removeValue(forKey:key) }
                    persist()
                }.disabled(testing)
            }
        }
        .navigationTitle("Essais sur cet iPhone").navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented:$showingTicket) {
            TicketDisplay(name:"Démonstration",event:"Essai · Aucun accès",token:Self.sample) { ok in
                save("Luminosité",ok ? "Niveau rétabli" : "À vérifier")
            }
        }
        .sheet(isPresented:$showingSMS) {
            Composer(phone:"",url:Self.portal) { status in
                journal.record(status, guest:sampleID)
                showingSMS = false
                save("Messages",status.rawValue)
                let stored = MessageHistory(localOnly:false,rehearsal:true)
                let pair = stored.receipts.filter { $0.guest == sampleID }.map(\.status)
                save("Historique",!journal.saveFailed && pair == [.cancelled,.prepared] ? "Annulation relue" : "À vérifier")
            }.ignoresSafeArea().interactiveDismissDisabled()
        }
    }

    @ViewBuilder private func result(_ key:String) -> some View {
        if let value = results[key] { LabeledContent(key,value:value).font(.subheadline) }
    }
    private func persist() {
        do {
            try FileManager.default.createDirectory(at:Self.report.deletingLastPathComponent(),withIntermediateDirectories:true)
            try JSONEncoder().encode(results).write(to:Self.report,options:[.atomic,.completeFileProtection])
        } catch { note = "Résultat non enregistré." }
    }
    private func save(_ key:String,_ value:String) { results[key] = value; persist() }

    private func read(_ code:String) {
        guard showingCamera && !testing && phase == .active else { return }
        showingCamera = false
        guard code == Self.sample else { note = "Présentez uniquement le QR d’essai."; return }
        testing = true
        Task {
            defer { testing = false }
            let start = ContinuousClock.now
            do {
                let request = URLRequest(url:Self.portal,cachePolicy:.reloadIgnoringLocalAndRemoteCacheData,timeoutInterval:8)
                let (data,response) = try await URLSession.shared.data(for:request)
                guard (response as? HTTPURLResponse)?.statusCode == 200,
                      String(decoding:data,as:UTF8.self).contains("EVENTY-ESSAI-V1") else {
                    note = "Page d’essai indisponible. Aucun accès."; return
                }
                let duration = start.duration(to:.now).components
                let ms = duration.seconds*1000 + duration.attoseconds/1_000_000_000_000_000
                let state = used ? "Doublon" : "Première lecture"
                save(state,"\(max(ms,1)) ms")
                if results["Hors ligne"] != nil { save("Reprise","Connexion rétablie") }
                Feedback.shared.scan(used ? "already_used" : "valid",audible:sounds)
                note = used ? "Essai · Passage déjà simulé." : "Essai · Première lecture réussie."
                used = true
            } catch {
                if (error as? URLError)?.code == .notConnectedToInternet { save("Hors ligne","Passage bloqué") }
                note = "Connexion indisponible. Aucun passage simulé."
                Feedback.shared.scan("network",audible:sounds)
            }
        }
    }
}
