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
    @AppStorage("eclipseOutdoor") private var outdoor=false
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
    private enum GateField {case door,badge}
    @FocusState private var gateField:GateField?
    @GestureState private var magnification:CGFloat=1
    @State private var zoom:CGFloat=1
    @State private var torch=false
    @State private var multi=false
    @State private var directory=false
    @State private var history=false
    @State private var immersive=false
    @State private var notes:[GateNote]=[]
    @State private var station=Station()
    @State private var count=0
    @State private var notice=""
    @State private var attempt=UUID()
    @State private var zone=""
    @State private var pendingSync=false
    @AppStorage("pulseBurst") private var burst=true
    @AppStorage("pulseLeft") private var left=false
    @AppStorage("pulseLarge") private var festival=false
    @AppStorage("pulseOLED") private var oled=false
    @AppStorage("pulseDevice") private var device=""
    @Environment(\.accessibilityReduceMotion) var reduced
    @Environment(\.accessibilityVoiceOverEnabled) var voiceOver
    private var running:Bool {
        camera && online && !multi && !directory && gateField==nil && !paused && !history && !importing && !typing && typed.isEmpty && phase == .active && desk.tab == 3 && !unavailable && !reading && imported == nil && desk.event?.canScan == true
    }
    private func signal(_ op:String) async {
        guard let id=desk.activeID,let client=desk.source as? Supabase else{return}
        do {
            let _: [String:String] = try await client.pulse(id,["op":op,"door":door,"badge":zone])
            guard desk.activeID==id else{return}
            if op=="sync" {pendingSync=false}
            notice=op=="zone" ? "Règle enregistrée pour cette porte" : "Signalement transmis à l’équipe"
        } catch {notice="Envoi impossible · contrôlez le réseau"}
    }
    private var headcount:some View {
        VStack {
            if let n=station.inside {
                Label("\(n) sur place",systemImage:"person.2.fill").font(.caption.bold().monospacedDigit())
                    .padding(.horizontal,12).padding(.vertical,7).liquid(.black.opacity(0.35))
            }
            if let n=station.duplicates,n>=3 {
                Label("\(n) doublons en 5 min",systemImage:"exclamationmark.triangle.fill")
                    .font(.caption.bold()).foregroundStyle(.orange).padding(6).background(.black.opacity(0.85),in:Capsule())
            }
        }.foregroundStyle(LensPalette.ivory).allowsHitTesting(false)
    }
    private var controls:some View {
        LensTools(paused:$paused,torch:$torch,history:$history,left:$left,festival:$festival,burst:$burst,
                  privacy:$privacy,immersive:$immersive,oled:$oled,count:$count) {Task{await signal("signal")}}
        .disabled(checking || entry != nil)
    }
    private func next() {
        entry=nil; typed=""; retryCode=nil; resultFocus=false; count=0
    }
    var body: some View {
        GeometryReader { geo in
        ZStack {
            if running,let event=desk.event {
                Camera(read:{ verify($0,event,fromCamera:true) },failed:{ unavailable = true },zoom:Double(zoom*magnification))
                    .ignoresSafeArea().accessibilityLabel("Viseur du scanner")
                    .overlay {
                        LinearGradient(stops:[.init(color:.black.opacity(0.94),location:0),
                            .init(color:.black.opacity(0.63),location:0.22),
                            .init(color:.clear,location:0.46),
                            .init(color:.black.opacity(0.29),location:0.65),
                            .init(color:.black.opacity(0.94),location:0.87)],
                            startPoint:.top,endPoint:.bottom).ignoresSafeArea().allowsHitTesting(false)
                    }
            }
            if immersive && running && entry == nil && !checking {
                VStack(spacing:16) {
                    Label((leaving ? "Sortie · " : "Entrée · ") + door,systemImage:leaving ? "arrow.up.right":"arrow.down.left")
                        .font(.subheadline.bold()).lineLimit(1).padding(.horizontal,16).frame(minHeight:44)
                        .foregroundStyle(leaving ? .orange:LensPalette.ivory).liquid(.black.opacity(0.32))
                    Text(desk.event?.name ?? "").font(.headline).lineLimit(1).shadow(radius:2)
                    PulseLens().overlay(alignment:.top){headcount}
                    Text(count == 0 ? "Un QR à la fois" : "\(count) place(s)").font(.headline)
                    controls
                    if !notice.isEmpty {Text(notice).font(.caption)}
                }.padding().simultaneousGesture(DragGesture(minimumDistance:70).onEnded{if $0.translation.height < -65 {history=true}})
            } else {

                scannerContent(height:geo.size.height)
            }
        }.background {
            Color.black.ignoresSafeArea()
            if !oled && !running {
                LinearGradient(colors:[LensPalette.champagne.opacity(0.10),.clear],startPoint:.topTrailing,endPoint:.center).ignoresSafeArea()
            }
        }
        .simultaneousGesture(MagnifyGesture()
            .updating($magnification){value,state,_ in state=value.magnification}
            .onEnded{value in zoom=min(6,max(1,zoom*value.magnification))})
        .animation(reduced ? nil:.smooth(duration:0.23),value:immersive)
        .animation(reduced ? nil:.smooth(duration:0.2),value:entry?.result)
        }
        .contrast(outdoor ? 1.28:1)
        .tint(LensPalette.champagne)
        .toolbar(immersive && running ? .hidden:.automatic,for:.tabBar)
        .toolbar(immersive && running ? .hidden:.automatic,for:.navigationBar)
        .sheet(isPresented:$multi) {
            if let e=desk.event {VisionDesk(event:e,door:door.clean.isEmpty ? "Entrée principale":door.clean,connected:online,privacy:privacy || desk.evening)}
        }
        .sheet(isPresented:$directory) {
            if let e=desk.event,e.delegation==nil,!privacy { GateDirectory(id:e.id) }
        }
        .sheet(isPresented:$history) {
            NavigationStack {
                List(notes){ note in
                    VStack(alignment:.leading) {
                        Text(Entry.label(note.result.result)).foregroundStyle(note.result.light)
                        if !privacy && !desk.evening,let name=note.result.name {Text(name)}
                        Text(note.door+" · "+note.date.formatted(date:.omitted,time:.standard)).font(.caption)
                    }
                }.navigationTitle("Derniers passages").overlay{if notes.isEmpty {Text("Aucun contrôle dans cette session")}}
                    .toolbar{Button("Fermer"){history=false}}
            }.presentationDetents([.medium,.large])
        }
        .onChange(of:torch){_,value in if !setLight(value) && value {torch=false;notice="Lampe indisponible"}}
        .onChange(of:running){if !running {torch=false;immersive=false}}
        .task(id:"\(desk.activeID?.uuidString ?? "")-\(door)-\(running)-\(online)") {
            guard running,let client=desk.source as? Supabase,let id=desk.activeID else{return}
            if device.isEmpty {device=UUID().uuidString}
            while !Task.isCancelled {
                if pendingSync {await signal("sync")}
                if let info:Station=try? await client.pulse(id,["op":"station","door":door.clean,"device":device]),!Task.isCancelled {station=info} else if !Task.isCancelled {station=Station()}
                try? await Task.sleep(for:.seconds(15))
            }
        }
        .task(id:entry?.result) {
            guard let entry else{return}
            notes.insert(GateNote(result:entry,door:door),at:0);notes=Array(notes.prefix(5))
            guard entry.result=="valid",burst,running,!voiceOver,entry.remaining==0 else{return}
            try? await Task.sleep(for:.milliseconds(festival ? 1950:1200))
            if !Task.isCancelled && running {next()}
        }
        .eventyPage(desk.evening ? "Mode soirée" : "Scanner")
        .toolbar{
            Menu {
                Toggle("Contraste extérieur",isOn:$outdoor)
                Toggle("Masquer les identités",isOn:$privacy)
                Toggle("Sons du scanner",isOn:$scanSounds)
                Button("Mode discret"){scanSounds=false;privacy=true}
            } label:{Image(systemName:"sun.max").accessibilityLabel("Ambiance du scanner")}
            if !desk.demo && camera && !leaving && count==0 {
                Button("Scanner un lot",systemImage:"square.stack.3d.up") {multi=true}
                    .disabled(checking || entry != nil || imported != nil)
            }
            if let event=desk.event,event.delegation==nil {
                if !privacy {
                    Button("Chercher un invité",systemImage:"magnifyingglass"){directory=true}
                        .disabled(checking || entry != nil)
                }
                NavigationLink {Radio(event:event)} label:{Image(systemName:"waveform").accessibilityLabel("Radio")}
            }
        }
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
            Feedback.shared.scan(result == "exit" ? "valid" : result, audible:scanSounds && !privacy)
        }
        .onChange(of:desk.activeID) { resetSession() }
        .onChange(of:desk.tab) { if desk.tab != 3 { desk.evening = false; resetSession() } }
        .onChange(of:phase) { if phase == .background { resetSession() } }
        .onDisappear { camera = false; resetSession() }
    }
    @ViewBuilder private func outcome(_ result:Entry,_ event:Event)->some View {
        let failed = result.result == "network"
        let duplicate = result.result == "already_used"
        let transfer = result.result == "transfer"
        VStack(spacing:14) {
            GateSeal(entry:result)
            Text(Entry.label(result.result)).font(.title.bold()).multilineTextAlignment(.center).foregroundStyle(result.light)
                .accessibilityAddTraits(.isHeader).accessibilityFocused($resultFocus)
                .accessibilityValue(result.seats.map { $0 == 1 ? "Une place" : "\($0) places" } ?? "")
            if result.result == "valid" {
                Text(result.vip == true ? "VIP · Entrée enregistrée" : "Entrée enregistrée").font(.headline)
                if let n=result.remaining,n>0 {Text("\(n) place(s) restante(s)").font(.headline)}
            }
            if duplicate,let previous=result.previous {Text("Dernière entrée · "+previous)}
            if result.result=="overflow" {Text("\(result.remaining ?? 0) place(s) disponible(s)")}
            if result.result=="uncertain" {Text("Ne faites entrer personne sans vérifier le journal.")}
            if transfer { Text("Demandez à l’invité d’ouvrir le lien sur son téléphone, puis scannez le QR du billet. Aucune entrée enregistrée.") }
            if duplicate { Text("Ce billet a déjà servi. Ne laissez pas entrer une deuxième fois.") }
            if !privacy && !desk.evening, let name = result.name { HStack {
                Text(name.split(separator:" ").prefix(2).compactMap{$0.first}.map(String.init).joined()).font(.headline).frame(width:48,height:48).background(LensPalette.champagne.opacity(0.19),in:Circle())
                Text(name).font(.title3.bold())
            }.padding(.horizontal,13).padding(.vertical,6).liquid().foregroundStyle(.white).transition(reduced ? .opacity:.scale(scale:0.84).combined(with:.opacity)) }
            if let seats = result.seats, seats > 1 {
                Text("\(seats) personnes").font(.headline)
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
        }.foregroundStyle(LensPalette.ivory).multilineTextAlignment(.center).dynamicTypeSize(festival ? .xxxLarge ... .accessibility5 : .xSmall ... .accessibility5)
            .frame(maxWidth:.infinity,minHeight:270).padding()
             .background {
                RoundedRectangle(cornerRadius:34).fill(oled || desk.evening ? Color.black:LensPalette.charcoal)
                    .overlay {RoundedRectangle(cornerRadius:34).fill(LinearGradient(colors:[result.light.opacity(0.15),.clear],startPoint:.top,endPoint:.center))}
                    .overlay {RoundedRectangle(cornerRadius:34).strokeBorder(.white.opacity(0.13))}
            }.transition(reduced ? .opacity:.opacity.combined(with:.scale(scale:0.97)))
        if failed, let retryCode {
            Button("Réessayer ce billet",systemImage:"arrow.clockwise") {
                entry = nil; verify(retryCode,event,retry:true)
            }.buttonStyle(.bordered).controlSize(.large).disabled(!online)
        }
        Button {next()} label:{
            Label("Scan suivant",systemImage:"viewfinder").font(.headline).foregroundStyle(Color.black)
                .frame(maxWidth:.infinity,minHeight:52).background(LensPalette.ivory,in:Capsule())
        }.buttonStyle(.plain)
    }
    private func scannerContent(height:CGFloat)->some View {
        ScrollView {
            VStack(spacing:Layout.gap) {
                if let event = desk.event {
                    if checking || entry != nil { Text(event.name).font(.headline).foregroundStyle(LensPalette.ivory) } else if desk.evening {
                        HStack {
                            Text(event.name).font(.headline)
                            Spacer()
                            Button("Quitter le mode soirée") { desk.evening = false }.frame(minHeight:44)
                        }
                    } else { GateHeader(online:online,locked:checking || reading || imported != nil) }
                    if event.canScan && !desk.demo && entry == nil && !checking {
                        HStack(spacing:10){
                            Image(systemName:"door.left.hand.open").foregroundStyle(LensPalette.champagne)
                            TextField("Porte",text:$door).font(.subheadline.weight(.medium)).focused($gateField,equals:.door).submitLabel(.done)
                            Toggle("Sortie",isOn:$leaving).font(.subheadline).fixedSize().tint(.orange)
                        }.padding(.horizontal,16).frame(minHeight:52)
                            .background(.black.opacity(0.45),in:Capsule())
                            .overlay {Capsule().strokeBorder(.white.opacity(0.16))}
                            .disabled(checking || entry != nil || imported != nil)
                        if leaving { Text("Sortie du groupe · un nouveau passage sera autorisé").font(.caption.bold()).foregroundStyle(.orange) }
                    }
                    if !desk.demo && entry == nil && !checking {
                        if let badge=station.badge {Label("Zone réservée · "+badge,systemImage:"lock.fill").foregroundStyle(.orange)}
                        if let high=station.traffic.max(by:{$0.value<$1.value}),high.value>=4,high.value*2 > station.traffic.values.reduce(0,+) {
                            Text("\(high.key) · \(high.value) passages en 5 min · Envisagez un renfort si la file s’allonge.").font(.caption.bold()).foregroundStyle(.orange)
                        }
                        if !notice.isEmpty {Text(notice).font(.caption.bold())}
                        if count>0 && !leaving {Text("Prochaine entrée · \(count) place(s)").foregroundStyle(LensPalette.champagne)}
                    }
                    if event.canScan && !desk.demo && event.delegation == nil && !running && entry == nil {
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
                        outcome(result,event)
                    } else {
                        if desk.demo {
                            DemoLens(event:event)
                            Text("Simulation locale").font(.headline).foregroundStyle(LensPalette.ivory)
                            ForEach(desk.people.filter { $0.ticketId != nil }) { g in
                                Button { if let token = desk.source.token(for:g) { verify(token,event) } } label: {
                                    HStack {
                                        Image(systemName:"qrcode")
                                        Text(g.name)
                                        Spacer()
                                        Text(g.usedAt == nil ? "Simuler" : "Déjà utilisé").font(.caption)
                                    }.padding().background(LensPalette.charcoal,in:RoundedRectangle(cornerRadius:18))
                                }.accessibilityIdentifier("simulate-"+g.firstName)
                            }
                            Button("Simuler un QR inconnu") { verify("invalid",event) }
                        } else {
                            if running {
                                PulseLens().frame(height:max(242,min(height-307,476))).overlay(alignment:.top){headcount}
                                VStack(spacing:6) {
                                    Text("Présentez un billet").font(.headline)
                                    HStack(spacing:8) {
                                        if burst && !leaving && !voiceOver {Label("Rafale",systemImage:"square.stack.3d.up.fill")}
                                        Text("Pincez pour zoomer")
                                    }.font(.caption.weight(.medium)).foregroundStyle(LensPalette.champagne)
                                }.shadow(color:.black,radius:4)
                            } else if paused && !unavailable {
                                Label("Caméra en pause",systemImage:"pause.circle").font(.headline)
                                    .foregroundStyle(LensPalette.ivory).padding(.vertical,24)
                            } else if unavailable {
                                ContentUnavailableView("Caméra indisponible",systemImage:"camera.fill",
                                    description:Text("Vérifiez les autorisations ou collez le lien du billet."))
                                Button("Réglages de l’iPhone") {
                                    if let url = URL(string:UIApplication.openSettingsURLString) { openURL(url) }
                                }
                            }
                            if camera && !unavailable && online {
                                controls.padding(.vertical,6)
                            }
                            if event.delegation == nil {
                                DisclosureGroup("Accès par badge") {
                                    TextField("Badge exigé · vide pour tous",text:$zone).textFieldStyle(.roundedBorder).focused($gateField,equals:.badge).submitLabel(.done)
                                    Button("Appliquer à cette porte"){gateField=nil;Task{await signal("zone")}}.disabled(door.clean.isEmpty)
                                }.padding().background(LensPalette.charcoal,in:RoundedRectangle(cornerRadius:20))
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
        }
    }
    private func resetSession() {
        multi=false;directory=false;zoom=1;gateField=nil;torch=false;immersive=false;notes=[];history=false;notice="";count=0;station=Station();zone="";pendingSync=false
        cycle = UUID()
        leaving = false
        checking = false
        reading = false; importing = false; imported = nil; picked = nil; scanImageError = nil
        entry = nil; typed = ""; retryCode = nil; latency = nil; typing = false
    }

    static func isTicket(_ value:String) -> Bool {
        value.utf8.count == 72 && value.range(of:"^(?:[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}){2}$",options:.regularExpression) != nil
    }

    private func verify(_ input: String,_ event: Event,fromCamera:Bool = false,retry:Bool=false) {
        guard desk.tab == 3, phase == .active, !checking, entry == nil, desk.activeID == event.id else { return }
        guard desk.demo || online else { return }
        guard !importing, !reading, picked == nil, imported == nil else { return }
        guard !fromCamera || (running && !paused && !typing && typed.isEmpty) else { return }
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
        if !retry {attempt=UUID()}
        let nonce=attempt, quantity=count
        checking = true; retryCode = nil; typed = ""
        Task {
            defer { if cycle == request { checking = false } }
            do {
                let result:Entry
                if let client=desk.source as? Supabase { result=try await client.gate(code,event:event.id,door:gateName,leaving:recordExit,count:quantity,request:nonce) }
                else {result=try await desk.source.check(code,event:event.id)}
                guard request == cycle, desk.activeID == event.id, desk.tab == 3, phase == .active else { return }
                latency = start.duration(to:.now)
                checking = false
                if let client=desk.source as? Supabase, !device.isEmpty {
                    Task {
                        let current=cycle
                        if let info:Station=try? await client.pulse(event.id,["op":"station","door":gateName,"device":device]),
                           current==cycle, desk.activeID==event.id, running {station=info}
                    }
                }
                entry = result
                Task { await desk.refresh() }
            } catch is SessionExpired { desk.expired = true }
            catch {
                guard request == cycle, desk.activeID == event.id, desk.tab == 3, phase == .active else { return }
                latency = start.duration(to:.now)
                if !(error is Failure) { desk.stale = true; retryCode = code;pendingSync=true }
                entry = Entry(result:error is Failure ? "event_closed" : "network")
            }
        }
    }
}

struct Camera: UIViewControllerRepresentable {
    let read: (String) -> Void
    let failed: () -> Void
    var zoom:Double?=nil
    var batch:(([String])->Void)?=nil
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIViewController(context:Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(recognizedDataTypes:[.barcode(symbologies:[.qr])],
                                               recognizesMultipleItems:true,isHighFrameRateTrackingEnabled:true,isPinchToZoomEnabled:zoom==nil,isGuidanceEnabled:false,isHighlightingEnabled:batch != nil)
        scanner.delegate = context.coordinator
        Task { @MainActor in
            do { try scanner.startScanning() } catch { failed() }
        }
        return scanner
    }
    func updateUIViewController(_ scanner:DataScannerViewController, context:Context) {
        context.coordinator.owner = self
        if let zoom,scanner.isScanning {
            scanner.zoomFactor=max(scanner.minZoomFactor,min(scanner.maxZoomFactor,zoom))
        }
    }
    static func dismantleUIViewController(_ scanner:DataScannerViewController,coordinator:Coordinator) {
        scanner.stopScanning()
        scanner.delegate = nil
    }
    @MainActor final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let focus=FocusFrame()
        func dataScanner(_ scanner:DataScannerViewController,didUpdate updatedItems:[RecognizedItem],allItems:[RecognizedItem]) {focus.trace(allItems,in:scanner)}
        var owner: Camera
        init(_ owner: Camera) { self.owner = owner }
        func dataScanner(_ scanner:DataScannerViewController,didAdd addedItems:[RecognizedItem],allItems:[RecognizedItem]) {
            focus.trace(allItems,in:scanner)
            if let batch=owner.batch {
                batch(allItems.compactMap{if case .barcode(let b)=$0 {return b.payloadStringValue};return nil})
                return
            }
            guard allItems.count==1 else{return}
            for item in addedItems {
                if case .barcode(let barcode) = item, let payload = barcode.payloadStringValue {
                    owner.read(payload)
                    return
                }
            }
        }
        func dataScanner(_ scanner:DataScannerViewController,didRemove removedItems:[RecognizedItem],allItems:[RecognizedItem]) {
            focus.trace(allItems,in:scanner)
            if owner.batch != nil || allItems.count==1 {dataScanner(scanner,didAdd:allItems,allItems:allItems)}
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
        let entered = guests.reduce(0) { $0 + $1.arrived }
        let waiting = guests.reduce(0) { $0 + ($1.status == .accepted ? $1.remaining : 0) }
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
