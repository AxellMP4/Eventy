import SwiftUI

@main
struct EventyApp: App {
    @UIApplicationDelegateAdaptor(EventyDelegate.self) private var delegate
    var body: some Scene {
        WindowGroup {
            Root().environment(\.locale,Locale(identifier:"fr_FR")).preferredColorScheme(.dark).tint(.ice)
        }
    }
}

extension Color {
    static let ice = Color(red:0.60,green:0.81,blue:1)
    static let surface = Color(red:0.098,green:0.108,blue:0.122)
    static let ink = Color.black
}

struct Root: View {
    @AppStorage("deviceLock") private var deviceLock = false
    @State private var unlocked = false
    @State private var verifying = false
    @State private var lockGeneration = 0
    @State private var introducing = ShortcutInbox.shared.pending == nil
    @State private var desk: Desk?
    @State private var email = ""
    @State private var fieldTests = false
    @State private var password = ""
    @State private var note: String?
    @State private var busy = false
    @Environment(\.scenePhase) private var phase

    var body: some View {
        ZStack {
            if deviceLock && !unlocked {
                VStack(spacing:24) {
                    Image("Emblem").resizable().frame(width:84,height:84).accessibilityHidden(true)
                    Button("Déverrouiller Eventy", systemImage:"lock.open") {
                        verifying = true
                        let generation = lockGeneration
                        Task {
                            let ok = await DeviceLock.verify()
                            if generation == lockGeneration && ok { unlocked = true }
                            verifying = false
                        }
                    }.buttonStyle(.borderedProminent).disabled(verifying)
                }
            } else if let desk {
                Workspace(desk:desk) { close(desk) }
                    .environment(desk)
                    .onChange(of:desk.expired) {
                        if desk.expired { close(desk); note = "Session expirée. Reconnectez-vous." }
                    }
                    .task(id:phase) {
                        guard phase == .active, let client = desk.source as? Supabase else { return }
                        await client.listen(desk)
                    }
                    .task(id:phase) {
                        guard phase == .active else { return }
                        while !Task.isCancelled {
                            await desk.refresh()
                            do { try await Task.sleep(for:.seconds(15)) } catch { break }
                        }
                    }
            } else {
                ScrollView {
                    VStack(alignment:.leading,spacing:20) {
                        Image("Emblem").resizable().frame(width:82,height:82)
                            .clipShape(RoundedRectangle(cornerRadius:20)).accessibilityHidden(true)
                        Text("Eventy").font(.system(.largeTitle,design:.rounded,weight:.bold))
                        Text("Espace organisateur").foregroundStyle(.secondary)
                        VStack(spacing:16) {
                            TextField("Adresse e-mail",text:$email)
                                .keyboardType(.emailAddress).textContentType(.username)
                                .textInputAutocapitalization(.never).autocorrectionDisabled()
                            Divider()
                            SecureField("Mot de passe",text:$password).textContentType(.password)
                        }.padding(20).background(Color.surface,in:RoundedRectangle(cornerRadius:20))
                        if let note { Text(note).font(.callout).foregroundStyle(.orange) }
                        Button { Task { await connect() } } label: {
                            if busy { ProgressView().frame(maxWidth:.infinity) }
                            else { Text("Se connecter").bold().frame(maxWidth:.infinity) }
                        }.buttonStyle(.borderedProminent).controlSize(.large).foregroundStyle(Color.ink)
                        .disabled(email.clean.isEmpty || password.isEmpty || busy)
                        #if DEBUG
                        Button("Essais sur cet iPhone") { fieldTests = true }
                        Button("Essayer la démonstration") { Task { await tryDemo() } }
                            .frame(maxWidth:.infinity).disabled(busy)
                        #endif
                    }.padding(28).padding(.top,46).frame(maxWidth:520)
                }.background(Color.ink.ignoresSafeArea())
                .task {
                    #if DEBUG
                    if CommandLine.arguments.contains("-eventy-demo") { await tryDemo(); return }
                    #endif
                    if Supabase.canResume { await connect(resume:true) }
                }
            }
        }
        .sheet(isPresented:$fieldTests) {
            NavigationStack {
                FieldTests().toolbar { Button("Fermer") { fieldTests = false } }
            }
        }
        .onChange(of:deviceLock) { unlocked = phase != .background }
        .onChange(of:phase) {
            if phase == .background { password = ""; unlocked = false; lockGeneration += 1 }
        }
        .onChange(of:introducing) {
            #if DEBUG
            if !introducing && CommandLine.arguments.contains("-eventy-field") { fieldTests = true }
            #endif
        }
        .allowsHitTesting(!introducing)
        .accessibilityHidden(introducing)
        .overlay {
            if introducing {
                LaunchBloom { introducing = false }
            }
        }
        .overlay {
            if phase == .background { Color.ink.ignoresSafeArea().overlay(Image("Emblem").resizable().frame(width:84,height:84)) }
        }
    }
    private func close(_ value: Desk) {
        if !value.demo { Task { await DoorLive.stop() } }
        (value.source as? Supabase)?.logout()
        desk = nil
        password = ""
        note = nil
    }
    private func connect(resume: Bool = false) async {
        guard !busy else { return }
        busy = true
        defer { busy = false; password = "" }
        let client = Supabase()
        do {
            if !resume { try await client.login(email.clean,password) }
            let state = Desk(client)
            state.apply(try await client.load())
            desk = state
        } catch is SessionExpired {
            client.logout()
            note = "Session expirée. Reconnectez-vous."
        } catch {
            note = (error as? Failure)?.message ?? "Serveur indisponible. Vérifiez la connexion."
            if error is Failure { client.logout() }
        }
    }
    #if DEBUG
    private func tryDemo() async {
        let state = Desk(Demo(),demo:true)
        await state.refresh()
        desk = state
    }
    #endif
}

struct Workspace: View {
    @Bindable var desk: Desk
    let logout: () -> Void
    @State private var settings = false
    @State private var newEvent = false
    @State private var guestPath: [UUID] = []
    @AppStorage("haptics") private var haptics = true
    @AppStorage("introFeedback") private var introFeedback = true
    @AppStorage("scanSounds") private var scanSounds = false
    @AppStorage("incomingAlerts") private var incomingAlerts = false
    @AppStorage("portal") private var portal = Supabase.portalURL

    var body: some View {
        VStack(spacing:0) {
            if desk.demo || desk.stale || desk.busy {
                HStack {
                    if desk.demo { Text("DÉMO · Données fictives").foregroundStyle(Color.ice) }
                    if desk.busy { ProgressView() }
                    if desk.stale {
                        Button("Hors ligne · Réessayer") { Task { await desk.refresh() } }.tint(.orange)
                    }
                }.font(.caption.bold()).frame(maxWidth:.infinity).padding(7).background(Color.surface)
            }
            if incomingAlerts, let id = desk.incoming, let e = desk.data.events.first(where: { $0.id == id }) {
                HStack {
                    Button("Nouvelle demande · " + e.name,systemImage:"bell.fill") {
                        desk.select(id,tab:2)
                        guestPath = []
                        desk.filter = .pending
                        desk.incoming = nil
                    }
                    Spacer()
                    Button("Masquer",systemImage:"xmark") { desk.incoming = nil }
                        .labelStyle(.iconOnly).frame(width:44,height:44)
                }.font(.subheadline).padding(.horizontal).background(Color.surface)
                    .sensoryFeedback(.success, trigger:desk.incoming) { _,value in haptics && value != nil }
            }
            TabView(selection:$desk.tab) {
                NavigationStack {
                    Home()
                        .toolbar {
                            ToolbarItem(placement:.topBarTrailing) {
                                Button { settings = true } label: {
                                    Image(systemName:"person.crop.circle").accessibilityLabel("Réglages")
                                }
                            }
                        }
                }.toolbar(.hidden,for:.tabBar).tabItem { Label("Accueil",systemImage:"square.grid.2x2.fill") }.tag(0)
                NavigationStack { EventsView() }
                    .toolbar(.hidden,for:.tabBar).tabItem { Label("Événements",systemImage:"calendar") }.tag(1)
                NavigationStack(path:$guestPath) { PeopleView(path:$guestPath) }
                    .toolbar(.hidden,for:.tabBar).tabItem { Label("Invités",systemImage:"person.2.fill") }.tag(2).badge(desk.count(.pending))
                NavigationStack { ScannerView().id(desk.activeID) }
                    .toolbar(.hidden,for:.tabBar).tabItem { Label("Scanner",systemImage:"qrcode.viewfinder") }.tag(3)
                NavigationStack { HistoryView() }
                    .toolbar(.hidden,for:.tabBar).tabItem { Label("Activité",systemImage:"clock.fill") }.tag(4)
            }
            .toolbar(.hidden,for:.tabBar)
            .safeAreaInset(edge:.bottom,spacing:0) { EventDock() }
            .sensoryFeedback(.selection,trigger:desk.tab) { _,_ in haptics }
            .onChange(of:desk.completedChanges) { Feedback.shared.play(.change) }
            .onChange(of:haptics) { if !haptics { Feedback.shared.cancel() } }
            .onChange(of:desk.stale) { if desk.stale { Feedback.shared.play(.attention) } }
            .sensoryFeedback(.selection,trigger:desk.filter) { _,_ in haptics && desk.tab == 2 }
            .sensoryFeedback(.selection,trigger:desk.scansOnly) { _,_ in haptics && desk.tab == 4 }
        }
        .onAppear { if portal.clean.isEmpty { portal = Supabase.portalURL } }
        .onChange(of:desk.activeID) { guestPath = [] }
        .onChange(of:desk.tab) {
            if desk.tab != 2 { guestPath = [] }
            if desk.tab != 3 { desk.evening = false }
        }
        .onChange(of:ShortcutInbox.shared.pending,initial:true) { _, command in
            guard let command else { return }
            ShortcutInbox.shared.pending = nil
            settings = false
            switch command {
            case .scan: desk.tab = 3
            case .pending:
                guestPath = []
                desk.filter = .pending
                desk.tab = 2
            case .create: newEvent = true
            case .activity:
                desk.scansOnly = true
                desk.tab = 4
            }
        }
        .sheet(isPresented:$newEvent) { EventEditor(event:Event(),new:true) }
        .alert("Eventy",isPresented:Binding(get:{ desk.message != nil },set:{ if !$0 { desk.message = nil } })) {
            Button("Fermer",role:.cancel) {}
        } message: { Text(desk.message ?? "") }
        .sheet(isPresented:$settings) {
            NavigationStack {
                Form {
                    NavigationLink { MessageSettings() } label: { Label("SMS des billets",systemImage:"message") }
                    NavigationLink { FieldTests() } label: { Label("Essais sur cet iPhone",systemImage:"checklist") }
                    PortalSettings(portal:$portal)
                    if !desk.demo { LockSettings() }
                    Section("Synchronisation") {
                        if !desk.demo {
                            Text(desk.live && !desk.stale ? "Synchronisation en direct" : "Actualisation toutes les 15 secondes")
                            Toggle("Alerter des nouvelles demandes",isOn:$incomingAlerts)
                            Text("Bannière dans Eventy quand l’application est ouverte.").font(.footnote)
                        }
                        if let date = desk.synced { LabeledContent("Dernière mise à jour",value:date.eventyTime) }
                        Button("Actualiser") { Task { await desk.refresh() } }
                    }
                    Section("Interactions") {
                        Toggle("Retours haptiques",isOn:$haptics)
                        Toggle("Vibrations de l’introduction",isOn:$introFeedback).disabled(!haptics)
                        Toggle("Sons du scanner",isOn:$scanSounds)
                        Button("Essayer le retour d’une entrée") {
                            Feedback.shared.scan("valid",audible:scanSounds)
                        }.disabled(!haptics && !scanSounds)
                        Text("Maintenez le doigt sur une carte, une fiche ou le graphique pour afficher ses raccourcis.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    Button(desk.demo ? "Quitter la démonstration" : "Se déconnecter",role:.destructive) {
                        settings = false
                        logout()
                    }.disabled(desk.busy)
                }.navigationTitle("Réglages")
                .toolbar { Button("Terminé") { settings = false } }
            }
        }
    }
}

extension URL {
    static func portal(_ string: String) -> URL? {
        guard let url = URL(string:string.clean), url.scheme == "https", url.host != nil,
              url.user == nil, url.password == nil, url.fragment == nil, url.query == nil else { return nil }
        return url
    }
}

private struct PortalSettings: View {
    @Binding var portal:String
    @State private var candidate = ""
    @State private var confirming = false
    @State private var authorizing = false
    @State private var denied = false
    var body: some View {
        Section("Portail d’invitation") {
            LabeledContent("Site actif",value:URL.portal(portal)?.host ?? "Indisponible")
            DisclosureGroup("Modifier le site") {
                TextField("https://…",text:$candidate).keyboardType(.URL)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                if candidate.clean != portal {
                    Button("Confirmer cette adresse") { confirming = true }
                        .disabled(URL.portal(candidate) == nil || authorizing)
                }
                Button("Rétablir le portail Eventy") { candidate = Supabase.portalURL }
                if denied { Text("Changement annulé. Adresse inchangée.").foregroundStyle(.orange) }
            }
            .onAppear { candidate = portal }
            .confirmationDialog("Confier les liens personnels à ce site ?",isPresented:$confirming,titleVisibility:.visible) {
                Button("Autoriser avec Face ID ou le code") {
                    let chosen = candidate.clean
                    authorizing = true
                    Task {
                        defer { authorizing = false }
                        guard await DeviceLock.verify() else { denied = true; return }
                        portal = chosen
                        candidate = chosen
                        denied = false
                    }
                }
            } message: { Text(candidate.clean + " recevra les demandes et les codes personnels des billets ouverts. Utilisez uniquement un portail que vous administrez.") }
        }
    }
}
