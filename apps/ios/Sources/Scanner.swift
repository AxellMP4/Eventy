import SwiftUI
import AVFoundation
import VisionKit
import Vision
import Network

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
    @State private var paused = false
    @State private var online = true
    @State private var cycle = UUID()
    @AccessibilityFocusState private var resultFocus: Bool
    @FocusState private var typing: Bool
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
                    if !online && !desk.demo {
                        Label("Hors ligne · Reconnectez-vous pour contrôler les billets.",systemImage:"wifi.slash")
                            .foregroundStyle(.orange).font(.callout.bold())
                    }
                    if !event.canScan {
                        ContentUnavailableView("Contrôle fermé",systemImage:"lock",
                            description:Text("Sélectionnez un événement publié, en cours ou à venir."))
                    } else if checking {
                        ProgressView("Vérification en cours…").frame(height:240)
                    } else if let result = entry {
                        let ok = result.result == "valid"
                        let failed = result.result == "network"
                        let duplicate = result.result == "already_used"
                        let transfer = result.result == "transfer"
                        VStack(spacing:14) {
                            Image(systemName:ok ? "checkmark.circle.fill" : failed ? "wifi.slash" : duplicate ? "clock.badge.exclamationmark.fill" : transfer ? "link" : "xmark.circle.fill")
                                .font(.system(size:72)).accessibilityHidden(true)
                            Text(Entry.label(result.result)).font(.title.bold()).multilineTextAlignment(.center)
                                .accessibilityAddTraits(.isHeader).accessibilityFocused($resultFocus)
                            if transfer { Text("Demandez à l’invité d’ouvrir le lien sur son téléphone, puis scannez le QR du billet. Aucune entrée enregistrée.") }
                            if duplicate { Text("Ce billet a déjà servi. Ne laissez pas entrer une deuxième fois.") }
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
                        }.foregroundStyle(ok ? Color.mint : failed || duplicate || transfer ? .orange : .red)
                            .frame(maxWidth:.infinity,minHeight:270).padding()
                            .background(Color.surface,in:RoundedRectangle(cornerRadius:26))
                        if failed, let retryCode {
                            Button("Réessayer ce billet",systemImage:"arrow.clockwise") {
                                entry = nil; verify(retryCode,event)
                            }.buttonStyle(.bordered).controlSize(.large).disabled(!online)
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
                            if camera && online && !paused && !typing && typed.isEmpty && phase == .active && desk.tab == 3 && !unavailable {
                                Camera(read:{ verify($0,event,fromCamera:true) },failed:{ unavailable = true })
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
                            if camera && !unavailable && online {
                                Button(paused ? "Reprendre la caméra" : "Suspendre la caméra",systemImage:paused ? "play.circle" : "pause.circle") {
                                    paused.toggle()
                                    if !paused { typed = ""; typing = false }
                                }.frame(minHeight:44)
                            }
                            SecureField("Lien ou code du billet",text:$typed).textFieldStyle(.roundedBorder)
                                .focused($typing).submitLabel(.done).onSubmit { typing = false }
                                .textInputAutocapitalization(.never).autocorrectionDisabled()
                            Button("Vérifier le billet") { verify(typed,event) }
                                .disabled(typed.clean.isEmpty || !online).buttonStyle(.borderedProminent)
                        }
                    }
                } else { EmptyEvents() }
            }.padding(.horizontal,Layout.margin).padding(.vertical,12)
        }.eventyPage("Scanner")
        .task(id:desk.tab) {
            guard desk.tab == 3, !desk.demo else { return }
            let monitor = NWPathMonitor()
            let statuses = AsyncStream<Bool>(bufferingPolicy:.bufferingNewest(1)) { continuation in
                monitor.pathUpdateHandler = { path in continuation.yield(path.status != .unsatisfied) }
            }
            monitor.start(queue:DispatchQueue(label:"Eventy.Scanner.Network"))
            defer { monitor.cancel() }
            for await status in statuses { online = status }
        }
        .task(id:CameraSession(phase:phase,tab:desk.tab,event:desk.activeID,canScan:desk.event?.canScan == true)) {
            guard phase == .active, !desk.demo, desk.tab == 3, desk.event?.canScan == true else { return }
            let granted = await AVCaptureDevice.requestAccess(for:.video)
            guard !Task.isCancelled else { return }
            camera = granted && DataScannerViewController.isSupported && DataScannerViewController.isAvailable
            unavailable = !camera
        }
        .onChange(of:entry?.result) { _, result in
            guard let result, phase == .active, desk.tab == 3 else { return }
            resultFocus = true
            Feedback.shared.scan(result, audible:scanSounds)
        }
        .onChange(of:desk.activeID) { resetSession() }
        .onChange(of:desk.tab) { if desk.tab != 3 { resetSession() } }
        .onChange(of:phase) { if phase == .background { resetSession() } }
        .onDisappear { camera = false; resetSession() }
    }
    private func resetSession() {
        cycle = UUID()
        checking = false
        entry = nil; typed = ""; retryCode = nil; latency = nil; typing = false
    }

    private func verify(_ input: String,_ event: Event,fromCamera:Bool = false) {
        guard desk.tab == 3, phase == .active, !checking, entry == nil, desk.activeID == event.id else { return }
        guard desk.demo || online else { return }
        guard !fromCamera || (!paused && !typing && typed.isEmpty) else { return }
        typing = false
        let request = cycle
        let start = ContinuousClock.now
        latency = nil
        if fromCamera && input.contains("#") {
            entry = Entry(result:URL(string:input)?.lastPathComponent == "billet" ? "transfer" : "invalid")
            return
        }
        let code = input.clean.components(separatedBy:"#").last ?? ""
        guard desk.demo || code.range(of:"^(?:[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}){2}$",options:.regularExpression) != nil
        else { entry = Entry(result:"invalid"); return }
        checking = true; retryCode = nil; typed = ""
        Task {
            defer { if cycle == request { checking = false } }
            do {
                let result = try await desk.source.check(code,event:event.id)
                guard request == cycle, desk.activeID == event.id, desk.tab == 3, phase == .active else { return }
                latency = start.duration(to:.now)
                checking = false
                entry = result
                Task { await desk.refresh() }
            } catch is SessionExpired { desk.expired = true }
            catch {
                guard request == cycle, desk.activeID == event.id, desk.tab == 3, phase == .active else { return }
                latency = start.duration(to:.now)
                if !(error is Failure) { desk.stale = true; retryCode = code }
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
