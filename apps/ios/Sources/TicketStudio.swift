import SwiftUI

private struct Perforation: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to:CGPoint(x:rect.minX,y:rect.midY))
            path.addLine(to:CGPoint(x:rect.maxX,y:rect.midY))
        }
    }
}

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
        let theme = event.ticketTheme
        let accent = event.ticketAccent
        let outline = RoundedRectangle(cornerRadius:CGFloat(event.ticketRadius),style:.continuous)
        VStack(spacing:12) {
            if event.perforated && !reverse {
                StubPass(event:event,name:name,seats:seats,token:token,enlarge:enlarge)
            } else {
            VStack(spacing:0) {
                TicketArt(event:event)
                VStack(alignment:.leading,spacing:9) {
                    Text(event.ticketLabel.isEmpty ? "Billet personnel" : event.ticketLabel)
                        .textCase(.uppercase).tracking(1.6).font(.caption.bold()).foregroundStyle(accent)
                    Text(name).font(.title2.bold()).accessibilityAddTraits(.isHeader)
                    Label(event.ticketDates,systemImage:"calendar")
                    Label(event.venue.isEmpty ? "Lieu à préciser" : event.venue,systemImage:"mappin.and.ellipse")
                    Label(seats > 1 ? "\(seats) places · Entrez ensemble" : "1 place · Entrée unique",systemImage:"person.2")
                        .foregroundStyle(accent).bold()
                }.font(.subheadline)
                 .frame(maxWidth:.infinity,alignment:.leading).padding(20)
                 .multilineTextAlignment(.leading)
                Perforation().stroke(accent.opacity(0.55),style:StrokeStyle(lineWidth:1,dash:[5,5]))
                    .padding(.horizontal,15).frame(height:20)
                    .overlay { HStack { Circle().offset(x:-10); Spacer(); Circle().offset(x:10) }
                        .foregroundStyle(.black).blendMode(.destinationOut) }
                Group {
                    if reverse {
                        VStack(alignment:.leading,spacing:10) {
                            Label("Infos pratiques",systemImage:"info.circle").font(.headline)
                            Text("Horaires indiqués en heure de Paris.")
                            if !event.practical.isEmpty { Text(event.practical) }
                            Text("Gardez ce billet confidentiel. Présentez le QR à l’entrée.")
                        }.multilineTextAlignment(.leading).frame(maxWidth:.infinity,minHeight:180,alignment:.topLeading)
                    } else if let token {
                        Button { enlarge?() } label: {
                            VStack(spacing:10) {
                                QR(value:token).frame(maxWidth:240)
                                Label("Agrandir le QR",systemImage:"arrow.up.left.and.arrow.down.right").font(.footnote.bold())
                            }
                        }.buttonStyle(.plain)
                         .accessibilityLabel("Agrandir le QR du billet de " + name)
                    } else {
                        HStack(spacing:14) {
                            Image(systemName:"qrcode").font(.system(size:50)).foregroundStyle(.black)
                                .padding(9).background(.white,in:RoundedRectangle(cornerRadius:10))
                            Text("Aperçu fictif\nAucun accès").font(.footnote.bold())
                        }
                    }
                }.padding(16)
            }
            .foregroundStyle(theme.ink)
            .background(LinearGradient(colors:[accent.opacity(0.12),.clear],startPoint:.topTrailing,endPoint:.bottomLeading))
            .background(Color(ticketRGB:theme.base))
            .overlay(outline.strokeBorder(accent.opacity(0.3)))
            .compositingGroup()
            .clipShape(outline)
            .shadow(color:accent.opacity(0.12),radius:20,y:6)
            }
            Button(reverse ? "Voir le recto" : "Voir le verso",systemImage:"arrow.triangle.2.circlepath") {
                withAnimation(reduced ? nil : .easeInOut(duration:0.22)) { reverse.toggle() }
            }.buttonStyle(.bordered)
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
                    if !event.perforated {
                        Button("Découvrir les 12 billets à talon",systemImage:"sparkles") {
                            if let i = catalog.styles.firstIndex(where:{ $0.layout == "foil" }) { event.chooseTheme(i) }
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
                        Text("Les 12 modèles à talon proposent un décor. Vous pouvez ensuite en choisir un autre.")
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
                        TextField("Ex. Balcon · Porte B",text:$event.ticketLabel).textFieldStyle(.roundedBorder)
                            .onChange(of:event.ticketLabel) {
                                let limited = String(event.ticketLabel.unicodeScalars.prefix(36))
                                if limited != event.ticketLabel { event.ticketLabel = limited }
                            }
                        Text("Visible par tous les invités de cet événement.").font(.footnote).foregroundStyle(.secondary)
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
