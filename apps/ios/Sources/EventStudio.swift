import SwiftUI
import MapKit

struct EventStudio: View {
    @Binding var event: Event
    @State private var surface = 0
    @Environment(\.accessibilityReduceMotion) private var reduced
    @AppStorage("haptics") private var haptics = true
    private var accent: Color {event.identityColor}

    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:16) {
                NavigationLink { EchoStudio(event:$event) } label: {
                    Label("Écho · Parcours de Jade",systemImage:"clock.arrow.2.circlepath").padding().frame(maxWidth:.infinity).liquid(accent.opacity(0.17))
                }
                Picker("Aperçu",selection:$surface) {
                    Text("Accueil").tag(0)
                    Text("Invitation").tag(1)
                    Text("Site").tag(2)
                    Text("Billet").tag(3)
                }.pickerStyle(.segmented)
                Group {
                    if surface == 0 {
                        EventHero(event:event,preview:true).padding(10).background { AmbientCover(event:event) }
                    } else if surface == 3 {
                        DesignedTicket(event:event,name:"Camille Martin",seats:1)
                    } else {
                        VStack(alignment:.leading,spacing:12) {
                            if surface == 1 && event.invitationFx {
                                Label("Invitation privée",systemImage:"envelope.open.fill").foregroundStyle(accent)
                            }
                            Landscape(event:event).overlay(BrandMark(identity:event.appearance)).frame(height:135).clipShape(RoundedRectangle(cornerRadius:CGFloat(event.ticketRadius)))
                            Text(event.name.isEmpty ? "Votre événement" : event.name)
                                .font(.system(.largeTitle,design:event.appearance.design,weight:.bold))
                            if !event.intro.isEmpty { Text(event.intro) }
                            Text(event.ticketDates).foregroundStyle(accent)
                            Label(event.venue.isEmpty ? "Lieu à préciser" : event.venue,systemImage:"mappin")
                            if surface == 2 {
                                if !event.program.isEmpty { Text(event.program).font(.callout.monospacedDigit()) }
                                if !event.practical.isEmpty { Text(event.practical) }
                                Text("Répondre à l’invitation").bold().frame(maxWidth:.infinity).padding(12)
                                    .foregroundStyle(.black).background(accent,in:RoundedRectangle(cornerRadius:event.appearance.button == "Carré" ? 5 : event.appearance.button == "Doux" ? 16 : 40))
                            }
                        }.frame(maxWidth:.infinity,alignment:.leading).padding().panel(CGFloat(event.ticketRadius))
                    }
                }.animation(reduced ? nil : .smooth(duration:0.25),value:surface)
                DisclosureGroup("Aperçu simultané") {
                    EventHero(event:event,compact:true,preview:true)
                    Landscape(event:event).overlay(BrandMark(identity:event.appearance)).frame(height:100).clipShape(RoundedRectangle(cornerRadius:16))
                    Text(event.intro.isEmpty ? "Invitation privée":event.intro).font(.subheadline)
                    Text("Répondre à l’invitation").font(.caption.bold()).padding(10).background(accent,in:Capsule()).foregroundStyle(.black)
                    DesignedTicket(event:event,name:"Camille Martin",seats:1)
                }.padding().panel()
                NavigationLink {LayerStudio(event:$event)} label:{
                    HStack {Label("Studio Pro · Composition et calques",systemImage:"square.3.layers.3d");Spacer();Image(systemName:"chevron.right")}.padding().liquid()
                }
                IdentityStudio(event:$event)
                Text("Ambiances coordonnées").font(.headline)
                ScrollView(.horizontal,showsIndicators:false) {
                    HStack {
                        ForEach(TicketCatalog.shared.styles.indices.filter { TicketCatalog.shared.styles[$0].scene != nil },id:\.self) { i in
                            let style = TicketCatalog.shared.styles[i]
                            Button {
                                event.chooseTheme(i)
                                if let scene = style.scene {
                                    event.art = scene; event.cover = ""; event.hue = 0
                                }
                                event.ticketArt = -2; event.ticketTint = 0; event.ticketFoil = true
                            } label: {
                                VStack {
                                    Landscape(event:Event(published:true,art:style.scene ?? -1),live:false)
                                        .frame(width:145,height:67).clipShape(RoundedRectangle(cornerRadius:12))
                                    Text(style.name).font(.caption.bold()).foregroundStyle(event.ticketStyle == i ? Color.ice : .white)
                                }
                            }.buttonStyle(.plain)
                        }
                    }
                }
                Text("Une ambiance remplace la couverture et le style du billet dans le brouillon. Revenez en arrière et enregistrez l’événement pour publier.").font(.footnote).foregroundStyle(.secondary)
                VStack(alignment:.leading,spacing:16) {
                    NavigationLink { CoverStudio(event:$event) } label: { Label("Couverture et animation",systemImage:"photo") }
                    NavigationLink { TicketStudio(event:$event) } label: { Label("Billet, encre et reflets",systemImage:"ticket") }
                    NavigationLink { SiteEditor(event:$event) } label: { Label("Textes et formulaire",systemImage:"text.alignleft") }
                    Toggle("Ouverture de l’enveloppe",isOn:$event.invitationFx)
                    Divider()
                    Text("Programme").font(.headline)
                    TextField("19 h 00 · Accueil\n20 h 30 · Dîner",text:$event.program,axis:.vertical)
                        .lineLimit(3...12).textFieldStyle(.roundedBorder)
                    Text("Une étape par ligne. Ajoutez « · » entre l’heure et le titre.").font(.caption).foregroundStyle(.secondary)
                    PinEditor(event:$event)
                }.padding().panel()
            }.padding()
        }.eventyPage("Studio de l’événement").scrollDismissesKeyboard(.interactively)
        .sensoryFeedback(.selection,trigger:event.ticketStyle) { _,_ in haptics }
    }
}

private struct PinEditor: View {
    @Binding var event: Event
    @State private var position = MapCameraPosition.automatic
    @State private var center: CLLocationCoordinate2D?
    @State private var searching = false
    @State private var message = ""
    private var saved: CLLocationCoordinate2D? {
        let coords = event.mapPin.split(separator:",").compactMap { Double($0) }
        guard coords.count == 2 else { return nil }
        return CLLocationCoordinate2D(latitude:coords[0],longitude:coords[1])
    }
    var body: some View {
        Divider()
        Text("Point de rendez-vous").font(.headline)
        Button(searching ? "Recherche…" : "Chercher le lieu dans Plans",systemImage:"map") {
            searching = true
            message = ""
            Task {
                defer { searching = false }
                let request = MKLocalSearch.Request()
                request.naturalLanguageQuery = event.venue
                if let response = try? await MKLocalSearch(request:request).start(),let point = response.mapItems.first?.placemark.coordinate {
                    locate(point)
                } else { message = "Lieu introuvable. Précisez l’adresse dans l’événement." }
            }
        }.disabled(searching || event.venue.clean.isEmpty)
        if !message.isEmpty { Text(message).font(.footnote) }
        if center != nil {
            Map(position:$position) { }.frame(height:190).clipShape(RoundedRectangle(cornerRadius:14))
                .overlay { Image(systemName:"plus.circle.fill").foregroundStyle(.white,.black).allowsHitTesting(false) }
                .onMapCameraChange { center = $0.region.center }
            Button("Publier le centre de la carte avec l’invitation") {
                if let center { event.mapPin = "\(center.latitude),\(center.longitude)" }
            }
        }
        if !event.mapPin.isEmpty {
            Label("Point choisi · visible sur le site après enregistrement",systemImage:"mappin.circle.fill").font(.caption)
            Button("Retirer la carte",role:.destructive) { event.mapPin = "";center = nil }
        }
        Text("La recherche envoie le lieu à Plans. Les invités peuvent charger la carte OpenStreetMap depuis leur invitation.").font(.caption).foregroundStyle(.secondary)
            .onAppear { if let saved { locate(saved) } }
    }
    private func locate(_ value:CLLocationCoordinate2D) {
        center = value
        position = .region(MKCoordinateRegion(center:value,latitudinalMeters:700,longitudinalMeters:700))
    }
}
