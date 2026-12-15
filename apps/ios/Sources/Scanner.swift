import SwiftUI
import AVFoundation
import VisionKit
import Vision

private struct CameraSession: Equatable {
    let phase: ScenePhase
    let tab:Int
    let event: UUID?
    let canScan:Bool
}

struct ScannerView: View {
    @Environment(Desk.self) private var desk
    @Environment(\.scenePhase) private var phase
    @Environment(\.openURL) private var openURL
    @State private var camera = false
    @State private var unavailable = false
    @State private var checking = false
    @State private var entry: Entry?
    @State private var typed = ""
    @State private var retryCode: String?
    @AppStorage("scanSounds") private var scanSounds = false
    @State private var latency: Duration?
    var body: some View {
        ScrollView {
            VStack(spacing:Layout.gap) {
                if let event = desk.event {
                    EventPicker().disabled(checking)
                    if !event.canScan {
                        ContentUnavailableView("Contrôle fermé",systemImage:"lock",
                            description:Text("Sélectionnez un événement publié, en cours ou à venir."))
                    } else if checking {
                        ProgressView("Vérification en cours…").frame(height:240)
                    } else if let result = entry {
                        let ok = result.result == "valid"
                        let failed = result.result == "network"
                        VStack(spacing:14) {
                            Image(systemName:ok ? "checkmark.circle.fill" : failed ? "wifi.slash" : "xmark.circle.fill")
                                .font(.system(size:72))
                            Text(Entry.label(result.result)).font(.title.bold()).multilineTextAlignment(.center)
                            if let name = result.name { Text(name).font(.title3.bold()).foregroundStyle(.white) }
                            if let seats = result.seats, seats > 1 {
                                Text("Groupe de \(seats) personnes").font(.headline)
                            }
                            if let date = result.usedAt { Text(date.eventyTime).foregroundStyle(.white) }
                            if let latency {
                                let parts = latency.components
                                let ms = parts.seconds * 1000 + parts.attoseconds / 1_000_000_000_000_000
                                Text("Vérification en \(max(1, ms)) ms")
                                    .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                            }
                            if failed { Text("Aucune autorisation confirmée. Rétablissez le réseau puis relancez le contrôle.") }
                        }.foregroundStyle(ok ? Color.mint : failed ? .orange : .red)
                            .frame(maxWidth:.infinity,minHeight:270).padding()
                            .background(Color.surface,in:RoundedRectangle(cornerRadius:26))
                        if failed, let retryCode {
                            Button("Réessayer ce billet",systemImage:"arrow.clockwise") {
                                entry = nil; verify(retryCode,event)
                            }.buttonStyle(.bordered).controlSize(.large)
                        }
                        Button { entry = nil; typed = ""; retryCode = nil } label: { Text("Scan suivant").font(.headline).frame(maxWidth:.infinity).foregroundStyle(Color.ink) }
                            .buttonStyle(.borderedProminent).controlSize(.large)
                    } else {
                        if desk.demo {
                            Text("Simulation locale").font(.headline)
                            ForEach(desk.people.filter { $0.ticketId != nil }) { g in
                                Button { if let token = desk.source.token(for:g) { verify(token,event) } } label: {
                                    HStack {
                                        Image(systemName:"qrcode")
                                        Text(g.name)
                                        Spacer()
                                        Text(g.usedAt == nil ? "Simuler" : "Déjà utilisé").font(.caption)
                                    }.padding().background(Color.surface,in:RoundedRectangle(cornerRadius:14))
                                }.accessibilityIdentifier("simulate-"+g.firstName)
                            }
                            Button("Simuler un QR inconnu") { verify("invalid",event) }
                        } else {
                            if camera && phase == .active && desk.tab == 3 && !unavailable {
                                Camera(read:{ verify($0,event) },failed:{ unavailable = true })
                                    .aspectRatio(1,contentMode:.fit)
                                    .clipShape(RoundedRectangle(cornerRadius:24))
                                    .overlay { Image(systemName:"viewfinder").font(.system(size:160,weight:.ultraLight)).foregroundStyle(.white) }
                                    .accessibilityLabel("Viseur du scanner")
                                Text("Présentez un seul QR dans le viseur.").font(.callout)
                            } else if unavailable {
                                ContentUnavailableView("Caméra indisponible",systemImage:"camera.fill",
                                    description:Text("Vérifiez les autorisations ou collez le lien du billet."))
                                Button("Réglages de l’iPhone") {
                                    if let url = URL(string:UIApplication.openSettingsURLString) { openURL(url) }
                                }
                            }
                            SecureField("Lien ou code du billet",text:$typed).textFieldStyle(.roundedBorder)
                                .textInputAutocapitalization(.never).autocorrectionDisabled()
                            Button("Vérifier le billet") { verify(typed,event) }
                                .disabled(typed.clean.isEmpty).buttonStyle(.borderedProminent)
                        }
                    }
                } else { EmptyEvents() }
            }.padding(.horizontal,Layout.margin).padding(.vertical,12)
        }.eventyPage("Scanner")
        .task(id:CameraSession(phase:phase,tab:desk.tab,event:desk.activeID,canScan:desk.event?.canScan == true)) {
            guard phase == .active, !desk.demo, desk.tab == 3, desk.event?.canScan == true else { return }
            let granted = await AVCaptureDevice.requestAccess(for:.video)
            guard !Task.isCancelled else { return }
            camera = granted && DataScannerViewController.isSupported && DataScannerViewController.isAvailable
            unavailable = !camera
        }
        .onChange(of:entry?.result) { _, result in
            guard let result, phase == .active, desk.tab == 3 else { return }
            Feedback.shared.scan(result, audible:scanSounds)
        }
        .onChange(of:desk.activeID) { retryCode = nil; entry = nil; typed = ""; latency = nil }
        .onChange(of:phase) { if phase == .background { retryCode = nil; entry = nil; typed = "" } }
        .onDisappear { camera = false; entry = nil; typed = ""; retryCode = nil }
    }
    private func verify(_ input: String,_ event: Event) {
        guard desk.tab == 3, phase == .active, !checking, entry == nil, desk.activeID == event.id else { return }
        let start = ContinuousClock.now
        latency = nil
        let code = input.clean.components(separatedBy:"#").last ?? ""
        guard desk.demo || code.range(of:"^(?:[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}){2}$",options:.regularExpression) != nil
        else { entry = Entry(result:"invalid"); return }
        checking = true; retryCode = nil; typed = ""
        Task {
            defer { checking = false }
            do {
                let result = try await desk.source.check(code,event:event.id)
                guard desk.activeID == event.id, desk.tab == 3, phase == .active else { return }
                latency = start.duration(to:.now)
                entry = result
                await desk.refresh()
            } catch is SessionExpired { desk.expired = true }
            catch {
                guard desk.activeID == event.id, desk.tab == 3, phase == .active else { return }
                latency = start.duration(to:.now)
                if error is URLError { desk.stale = true; retryCode = code }
                entry = Entry(result:error is Failure ? "event_closed" : "network")
            }
        }
    }
}

struct Camera: UIViewControllerRepresentable {
    let read: (String) -> Void
    let failed: () -> Void
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIViewController(context:Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(recognizedDataTypes:[.barcode(symbologies:[.qr])],
                                               recognizesMultipleItems:false,isHighlightingEnabled:true)
        scanner.delegate = context.coordinator
        Task { @MainActor in
            do { try scanner.startScanning() } catch { failed() }
        }
        return scanner
    }
    func updateUIViewController(_ scanner:DataScannerViewController, context:Context) { context.coordinator.owner = self }
    static func dismantleUIViewController(_ scanner:DataScannerViewController,coordinator:Coordinator) {
        scanner.stopScanning()
        scanner.delegate = nil
    }
    @MainActor final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        var owner: Camera
        init(_ owner: Camera) { self.owner = owner }
        func dataScanner(_ scanner:DataScannerViewController,didAdd addedItems:[RecognizedItem],allItems:[RecognizedItem]) {
            for item in addedItems {
                if case .barcode(let barcode) = item, let payload = barcode.payloadStringValue {
                    owner.read(payload)
                    return
                }
            }
        }
        func dataScanner(_ scanner:DataScannerViewController,becameUnavailableWithError error:DataScannerViewController.ScanningUnavailable) {
            owner.failed()
        }
    }
}
