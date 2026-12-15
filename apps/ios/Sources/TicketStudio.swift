import SwiftUI

struct DesignedTicket: View {
    let event: Event
    let name: String
    let seats: Int
    var token: String?
    var enlarge: (() -> Void)?
    @State private var reverse = false
    @Environment(\.accessibilityReduceMotion) private var reduced
    @AppStorage("haptics") private var haptics = true

    var body: some View {
        VStack(spacing:16) {
            if reverse {
                VStack(alignment:.leading,spacing:10) {
                    Text(event.name.isEmpty ? "Votre événement" : event.name).font(.title2.bold())
                    Text(name).font(.headline)
                    Label(event.ticketDates + " · Paris",systemImage:"calendar")
                    Label(event.venue,systemImage:"mappin")
                    Label(seats > 1 ? "\(seats) places · Entrez ensemble" : "1 place · Entrée unique",systemImage:"person.2")
                    if !event.ticketLabel.isEmpty { Text(event.ticketLabel).bold() }
                    if !event.program.isEmpty { Text(event.program) }
                    if !event.practical.isEmpty { Text(event.practical) }
                }.frame(maxWidth:.infinity,alignment:.leading).multilineTextAlignment(.leading).padding(20).panel(22)
            } else {
                AdmissionPass(event:event,name:name,seats:seats,token:token)
                    .overlay(alignment:.trailing) {
                        if let enlarge {
                            GeometryReader { geo in
                                Button(action:enlarge) { Color.clear.contentShape(Rectangle()) }
                                    .buttonStyle(.plain)
                                    .frame(width:geo.size.width*0.26,height:geo.size.height)
                                    .frame(maxWidth:.infinity,alignment:.trailing)
                                    .accessibilityLabel("Agrandir le QR")
                            }
                        }
                    }
                if token == nil { Text("Aperçu fictif · Aucun accès").font(.footnote).foregroundStyle(.secondary) }
                else if seats > 1 { Text("\(seats) places · Entrez ensemble").font(.headline) }
            }
            Button(reverse ? "Voir le recto" : "Voir les informations",systemImage:"arrow.triangle.2.circlepath") {
                withAnimation(reduced ? nil : .easeInOut(duration:0.22)) { reverse.toggle() }
            }.buttonStyle(.bordered).frame(minHeight:44)
        }
        .sensoryFeedback(.selection,trigger:reverse) { _,_ in haptics }
    }
}

struct TicketStudio: View {
    @Binding var event: Event
    @Environment(\.accessibilityReduceMotion) private var reduced
    @AppStorage("haptics") private var haptics = true
    @State private var gallery = false
    private let catalog = TicketCatalog.shared

    var body: some View {
        ScrollViewReader { reader in
            ScrollView {
                VStack(alignment:.leading,spacing:18) {
                    DesignedTicket(event:event,name:"Camille Martin",seats:event.maxExtra > 0 ? 2 : 1)
                        .id("preview")
                    HStack {
                        Text(event.ticketTheme.name).font(.headline)
                        Spacer()
                        Text("Modèle \(event.ticketStyle + 1) sur \(catalog.styles.count)")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    if !event.usesStage || !event.ticketFoil || event.ticketTheme.scene != 39 {
                        Button("Choisir Nuit holographique",systemImage:"sparkles") {
                            if let i = catalog.styles.firstIndex(where:{ $0.scene == 39 }) {
                                event.chooseTheme(i)
                                event.ticketFoil = true
                            }
                        }.buttonStyle(.bordered)
                    }
                    ScrollViewReader { carousel in
                        ScrollView(.horizontal,showsIndicators:false) {
                            LazyHStack(spacing:12) {
                                ForEach(catalog.styles.indices,id:\.self) { i in
                                    let sample = sampleEvent(i)
                                    Button {
                                        event.chooseTheme(i)
                                    } label: {
                                        VStack(spacing:0) {
                                            TicketArt(event:sample,mini:true)
                                            HStack {
                                                Text(sample.ticketTheme.mark)
                                                Spacer()
                                                Image(systemName:i == event.ticketStyle ? "checkmark.circle.fill" : "circle")
                                            }.padding(10).foregroundStyle(sample.ticketAccent)
                                        }.background(Color(ticketRGB:sample.ticketTheme.base))
                                         .clipShape(RoundedRectangle(cornerRadius:15))
                                         .overlay(RoundedRectangle(cornerRadius:15).strokeBorder(i == event.ticketStyle ? Color.ice : .clear,lineWidth:2))
                                    }.buttonStyle(.plain).frame(width:162)
                                     .accessibilityLabel(sample.ticketTheme.name)
                                     .accessibilityAddTraits(i == event.ticketStyle ? .isSelected : [])
                                     .id(i)
                                }
                            }
                        }.onAppear { carousel.scrollTo(event.ticketStyle,anchor:.center) }
                        .onChange(of:event.ticketStyle) { carousel.scrollTo(event.ticketStyle,anchor:.center) }
                    }
                    VStack(alignment:.leading,spacing:14) {
                        Text("Chaque billet possède un talon. Les 12 ambiances proposent un décor que vous pouvez changer.")
                            .font(.footnote).foregroundStyle(.secondary)
                        Button { gallery = true } label: {
                            HStack {
                                Label("Illustration",systemImage:"photo")
                                Spacer()
                                Text(Scenery.names.indices.contains(event.ticketArt) ? Scenery.names[event.ticketArt] : "Couverture")
                                Image(systemName:"chevron.right")
                            }
                        }.frame(minHeight:44)
                        Divider()
                        Text("Mention sur le billet").font(.headline)
                        TextField("Ex. Porte B · Fosse",text:$event.ticketLabel).textFieldStyle(.roundedBorder)
                            .onChange(of:event.ticketLabel) {
                                let limited = String(event.ticketLabel.unicodeScalars.prefix(36))
                                if limited != event.ticketLabel { event.ticketLabel = limited }
                            }
                        Text("Séparez la porte et l’accès par un point médian · pour les afficher en deux colonnes. Visible sur tous les billets.").font(.footnote).foregroundStyle(.secondary)
                        Divider()
                        Picker("Encre",selection:$event.ticketTint) {
                            Text("Du modèle").tag(0)
                            ForEach(catalog.inks.indices,id:\.self) { i in Text(catalog.inks[i].name).tag(i+1) }
                        }.tint(.ice)
                        HStack {
                            Text("Angles")
                            Slider(value:Binding(get:{ Double(event.ticketRadius) },set:{ event.ticketRadius = Int($0) }),in:0...36,step:1)
                                .accessibilityLabel("Rayon des angles")
                            Text("\(event.ticketRadius)").monospacedDigit()
                        }
                        Divider()
                        Picker("Matière",selection:$event.appearance.material) {
                            ForEach(Identity.finishes,id:\.self) { Text($0) }
                        }
                        Toggle("Reflets holographiques",isOn:$event.ticketFoil)
                        Text("Relief à l’inclinaison").font(.headline)
                        Picker("Relief à l’inclinaison",selection:$event.ticketTilt) {
                            Text("Aucun").tag(0)
                            Text("Doux").tag(1)
                            Text("Moyen").tag(2)
                            Text("Fort").tag(3)
                        }.pickerStyle(.segmented)
                        Text(reduced ? "Réduire les animations est activé sur cet appareil." : "Inclinez l’iPhone ou faites glisser le doigt sur le paysage. Le QR reste fixe.")
                            .foregroundStyle(.secondary).font(.footnote)
                    }.padding().panel()
                    Button("Revoir le billet",systemImage:"arrow.up") {
                        withAnimation(reduced ? nil : .snappy) { reader.scrollTo("preview",anchor:.top) }
                    }.buttonStyle(.bordered)
                    Text("Revenez à l’événement et enregistrez pour appliquer le modèle aux billets actifs.")
                        .font(.footnote).foregroundStyle(.secondary)
                }.padding(18)
            }.scrollDismissesKeyboard(.interactively)
        }
        .eventyPage("Studio du billet")
        .sensoryFeedback(.selection,trigger:event.ticketStyle) { _,_ in haptics }
        .sensoryFeedback(.selection,trigger:event.ticketTilt) { _,_ in haptics }
        .sheet(isPresented:$gallery) {
            NavigationStack {
                ScrollView {
                    Button("Suivre la couverture de l’événement",systemImage:"link") {
                        event.ticketArt = -2
                        gallery = false
                    }.buttonStyle(.bordered)
                    LazyVGrid(columns:[GridItem(.adaptive(minimum:136))],spacing:16) {
                        ForEach(Scenery.names.indices,id:\.self) { i in
                            Button {
                                event.ticketArt = i
                                gallery = false
                            } label: {
                                VStack {
                                    Landscape(event:artEvent(i),live:false).frame(height:76)
                                        .clipShape(RoundedRectangle(cornerRadius:12))
                                    Text(Scenery.names[i]).font(.caption)
                                }.foregroundStyle(event.ticketArt == i ? Color.ice : .white)
                            }
                        }
                    }.padding()
                }.eventyPage("Illustration du billet")
                 .toolbar { Button("Fermer") { gallery = false } }
            }
        }
    }

    private func sampleEvent(_ style: Int) -> Event {
        var sample = event
        sample.chooseTheme(style)
        return sample
    }

    private func artEvent(_ index: Int) -> Event {
        var sample = event
        sample.ticketArt = index
        return sample.ticketScene
    }
}
