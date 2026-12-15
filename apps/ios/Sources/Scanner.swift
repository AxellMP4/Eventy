import SwiftUI
import AVFoundation
import VisionKit
import Vision
import Network
import PhotosUI
import ImageIO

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
    @AppStorage("gateName") private var door="Entrée principale"
    @State private var leaving=false
    @State private var camera = false
    @State private var paused = false
    @State private var online = true
    @State private var cycle = UUID()
    @State private var importing = false
    @State private var picked: PhotosPickerItem?
    @State private var scanImageError: String?
    @State private var imported: String?
    @State private var reading = false
    @AppStorage("scanPrivacy") private var privacy = false
    @AccessibilityFocusState private var nextFocus: Bool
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
                    if desk.evening {
                        HStack {
                            Text(event.name).font(.headline)
                            Spacer()
                            Button("Quitter le mode soirée") { desk.evening = false }.frame(minHeight:44)
                        }
                    } else { EventPicker().disabled(checking || reading) }
                    if event.canScan && !desk.demo {
                        HStack {
                            TextField("Porte",text:$door).textFieldStyle(.roundedBorder)
                            Toggle("Sortie",isOn:$leaving).fixedSize().tint(.orange)
                        }.disabled(checking || entry != nil || imported != nil)
                        if leaving { Text("Sortie du groupe · un nouveau passage sera autorisé").font(.caption.bold()).foregroundStyle(.orange) }
                    }
                    if event.canScan && !desk.demo && event.delegation == nil {
                        AdmissionSummary(guests:desk.people,capacity:event.capacity,stale:desk.stale || !online)
                    }
                    if !online && !desk.demo {
                        Label("Hors ligne · Reconnectez-vous pour contrôler les billets.",systemImage:"wifi.slash")
                            .foregroundStyle(.orange).font(.callout.bold())
                    }
                    if !event.canScan {
                        ContentUnavailableView("Contrôle fermé",systemImage:"lock",
                            description:Text("Sélectionnez un événement publié, en cours ou à venir."))
                    } else if reading {
                        ProgressView("Lecture de la photo…").frame(minHeight:200)
                    } else if let code = imported {
                        VStack(spacing:16) {
                            Label("Un QR de billet détecté",systemImage:"photo.badge.checkmark").font(.headline)
                            Text((leaving ? "Enregistrer une sortie pour " : "Enregistrer une entrée pour ") + event.name + " si le billet est valide ?")
                            Button(leaving ? "Enregistrer la sortie" : "Contrôler et enregistrer l’entrée") {
                                imported = nil
                                verify(code,event)
                            }.buttonStyle(.borderedProminent).controlSize(.large).disabled(!online)
                            Button("Annuler",role:.cancel) { imported = nil }.frame(minHeight:44)
                        }.padding().multilineTextAlignment(.center).panel()
                    } else if checking {
                        ProgressView("Vérification en cours…").frame(height:240)
                    } else if let result = entry {
                        let ok = result.result == "valid" || result.result == "exit"
                        let failed = result.result == "network"
                        let duplicate = result.result == "already_used"
                        let transfer = result.result == "transfer"
                        VStack(spacing:14) {
                            Image(systemName:ok ? "checkmark.circle.fill" : failed ? "wifi.slash" : duplicate ? "clock.badge.exclamationmark.fill" : transfer ? "link" : "xmark.circle.fill")
                                .font(.system(size:72)).accessibilityHidden(true)
                            Text(Entry.label(result.result)).font(.title.bold()).multilineTextAlignment(.center)
                                .accessibilityAddTraits(.isHeader).accessibilityFocused($resultFocus)
                                .accessibilityValue(result.seats.map { $0 == 1 ? "Une place" : "\($0) places" } ?? "")
                            if result.result == "valid" { Text("Entrée enregistrée").font(.headline) }
                            if transfer { Text("Demandez à l’invité d’ouvrir le lien sur son téléphone, puis scannez le QR du billet. Aucune entrée enregistrée.") }
                            if duplicate { Text("Ce billet a déjà servi. Ne laissez pas entrer une deuxième fois.") }
                            if !privacy && !desk.evening, let name = result.name { Text(name).font(.title3.bold()).foregroundStyle(.white) }
                            if let seats = result.seats, seats > 1 {
                                Text("Groupe de \(seats) personnes").font(.headline)
                            }
                            if let date = result.usedAt {
                                Text("Passage à " + date.formatted(.dateTime.hour().minute().second().locale(Locale(identifier:"fr_FR"))))
                                    .font(.subheadline.monospacedDigit()).foregroundStyle(.white)
                            }
                            if let latency {
                                let parts = latency.components
                                let ms = parts.seconds * 1000 + parts.attoseconds / 1_000_000_000_000_000
                                Text("Vérification en \(max(1, ms)) ms")
                                    .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                            }
                            if failed { Text("Aucune autorisation confirmée. Rétablissez le réseau puis relancez le contrôle.") }
                        }.foregroundStyle(ok ? Color.mint : failed || duplicate || transfer ? .orange : .red)
                            .frame(maxWidth:.infinity,minHeight:270).padding()
                            .background(desk.evening ? Color.black : Color.surface,in:RoundedRectangle(cornerRadius:26))
                            .overlay { DoorGlow(success:ok) }
                        if failed, let retryCode {
                            Button("Réessayer ce billet",systemImage:"arrow.clockwise") {
                                entry = nil; verify(retryCode,event)
                            }.buttonStyle(.bordered).controlSize(.large).disabled(!online)
                        }
                        Button { entry = nil; typed = ""; retryCode = nil; resultFocus = false } label: { Text("Scan suivant").font(.headline).frame(maxWidth:.infinity).foregroundStyle(Color.ink) }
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
                            if camera && online && !paused && !importing && !typing && typed.isEmpty && phase == .active && desk.tab == 3 && !unavailable {
                                Camera(read:{ verify($0,event,fromCamera:true) },failed:{ unavailable = true })
                                    .aspectRatio(1,contentMode:.fit)
                                    .clipShape(RoundedRectangle(cornerRadius:24))
                                    .overlay { Image(systemName:"viewfinder").font(.system(size:160,weight:.ultraLight)).foregroundStyle(.mint).shadow(color:.mint,radius:12) }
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
                                    if !paused { typed = ""; typing = false; scanImageError = nil }
                                }.frame(minHeight:44)
                            }
                            if !desk.evening || unavailable {
                            Button("Lire un QR depuis Photos",systemImage:"photo.on.rectangle") {
                                typing = false; typed = ""; scanImageError = nil
                                importing = true
                            }.frame(minHeight:44)
                            if let scanImageError {
                                Text(scanImageError).font(.callout).foregroundStyle(.orange).accessibilityFocused($nextFocus)
                            }
                            SecureField("Lien ou code du billet",text:$typed).textFieldStyle(.roundedBorder)
                                .focused($typing).submitLabel(.done).onSubmit { typing = false }
                                .textInputAutocapitalization(.never).autocorrectionDisabled()
                            Button("Vérifier le billet") { verify(typed,event) }
                                .disabled(typed.clean.isEmpty || !online).buttonStyle(.borderedProminent)
                            }
                        }
                    }
                } else { EmptyEvents() }
            }.padding(.horizontal,Layout.margin).padding(.vertical,12)
        }.eventyPage((desk.evening ? "Mode soirée" : "Scanner") + (desk.demo ? " · Démo" : ""))
        .photosPicker(isPresented:$importing,selection:$picked,matching:.images)
        .onChange(of:picked) { _,item in
            guard let item else { return }
            let generation = cycle
            reading = true
            Task {
                let payload = await TicketImageReader.read(item)
                guard generation == cycle else { return }
                picked = nil; reading = false
                guard phase != .background, desk.tab == 3 else { return }
                if let payload, Self.isTicket(payload) {
                    imported = payload
                } else {
                    paused = true
                    scanImageError = "Choisissez une image nette avec un seul QR de billet Eventy. Le lien de transfert ne donne pas accès à l’événement."
                    nextFocus = true
                }
            }
        }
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
            Feedback.shared.scan(result == "exit" ? "valid" : result, audible:scanSounds)
        }
        .onChange(of:desk.activeID) { resetSession() }
        .onChange(of:desk.tab) { if desk.tab != 3 { desk.evening = false; resetSession() } }
        .onChange(of:phase) { if phase == .background { resetSession() } }
        .onDisappear { camera = false; resetSession() }
    }
    private func resetSession() {
        cycle = UUID()
        leaving = false
        checking = false
        reading = false; importing = false; imported = nil; picked = nil; scanImageError = nil
        entry = nil; typed = ""; retryCode = nil; latency = nil; typing = false
    }

    private static func isTicket(_ value:String) -> Bool {
        value.utf8.count == 72 && value.range(of:"^(?:[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}){2}$",options:.regularExpression) != nil
    }

    private func verify(_ input: String,_ event: Event,fromCamera:Bool = false) {
        guard desk.tab == 3, phase == .active, !checking, entry == nil, desk.activeID == event.id else { return }
        guard desk.demo || online else { return }
        guard !importing, !reading, picked == nil, imported == nil else { return }
        guard !fromCamera || (!paused && !typing && typed.isEmpty) else { return }
        typing = false
        scanImageError = nil
        let request = cycle
        let start = ContinuousClock.now
        latency = nil
        if fromCamera && input.contains("#") {
            entry = Entry(result:URL(string:input)?.lastPathComponent == "billet" ? "transfer" : "invalid")
            return
        }
        let code = input.clean.components(separatedBy:"#").last ?? ""
        guard desk.demo || Self.isTicket(code)
        else { entry = Entry(result:"invalid"); return }
        let recordExit=leaving
        let gateName=door.clean.isEmpty ? "Entrée principale" : door.clean
        checking = true; retryCode = nil; typed = ""
        Task {
            defer { if cycle == request { checking = false } }
            do {
                let result:Entry
                if let client=desk.source as? Supabase { result=try await client.gate(code,event:event.id,door:gateName,leaving:recordExit) }
                else {result=try await desk.source.check(code,event:event.id)}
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


private enum TicketImageReader {
    nonisolated static func read(_ item: PhotosPickerItem) async -> String? {
        guard let data = try? await item.loadTransferable(type:Data.self), data.count <= 25_000_000,
              let source = CGImageSourceCreateWithData(data as CFData,nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source,0,[
                kCGImageSourceCreateThumbnailFromImageAlways:true,
                kCGImageSourceCreateThumbnailWithTransform:true,
                kCGImageSourceThumbnailMaxPixelSize:2400
              ] as CFDictionary) else { return nil }
        let request = VNDetectBarcodesRequest()
        request.symbologies = [.qr]
        do { try VNImageRequestHandler(cgImage:image,options:[:]).perform([request]) }
        catch { return nil }
        guard let codes = request.results, codes.count == 1 else { return nil }
        return codes.first?.payloadStringValue
    }
}

private struct AdmissionSummary: View {
    let guests: [Guest]
    let capacity: Int?
    let stale: Bool
    @AppStorage("scanPrivacy") private var privacy = false
    @Environment(\.dynamicTypeSize) private var size

    var body: some View {
        let entered = guests.reduce(0) { $0 + ($1.usedAt == nil ? 0 : $1.seats) }
        let waiting = guests.reduce(0) { $0 + ($1.status == .accepted && $1.usedAt == nil ? $1.seats : 0) }
        let layout = size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment:.leading)) : AnyLayout(HStackLayout(spacing:12))
        layout {
            VStack(alignment:.leading,spacing:4) {
                Text(capacity.map { "Entrées · \(entered) / \($0)" } ?? "Entrées · \(entered)")
                    .font(.headline.monospacedDigit())
                Text("\(waiting) places en attente d’entrée").font(.subheadline)
                if stale { Text("Dernier relevé connu").font(.caption).foregroundStyle(.orange) }
            }.accessibilityElement(children:.combine)
            Spacer(minLength:0)
            Button { privacy.toggle() } label: {
                Label(privacy ? "Noms masqués" : "Masquer les noms",systemImage:privacy ? "eye.slash.fill" : "eye")
                    .font(.caption.bold()).frame(minHeight:44)
            }.accessibilityLabel(privacy ? "Afficher les noms à chaque contrôle" : "Masquer les noms à chaque contrôle")
            .accessibilityValue(privacy ? "Mode discret actif" : "Mode discret inactif")
        }.padding(.horizontal,14).padding(.vertical,10).panel(18)
    }
}
