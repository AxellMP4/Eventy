import SwiftUI

extension Guest {
    static let swatches: [Color] = [.ice,.mint,.cyan,.indigo,.purple,.pink,.orange,.yellow]
    static let shades = ["Glacier","Menthe","Lagon","Indigo","Lilas","Rose","Corail","Soleil"]
    var accent: Color { Self.swatches.indices.contains(tint) ? Self.swatches[tint] : .ice }
    var emblem: String? {
        guard let first = badge.clean.first, first.unicodeScalars.contains(where: { $0.properties.isEmojiPresentation }) else { return nil }
        return String(first)
    }
    var initials: String { String((firstName.clean.prefix(1) + lastName.clean.prefix(1)).uppercased().prefix(2)) }
    var validPhone: Bool { phone.normalizedPhone.range(of:"^[+][1-9][0-9]{7,14}$",options:.regularExpression) != nil }
    var fieldsReady: Int {
        [firstName.clean,lastName.clean].filter { (1...64).contains($0.unicodeScalars.count) }.count + (validPhone ? 1 : 0)
    }
}

struct GuestBadge: View {
    let guest: Guest
    var live = true
    @AppStorage("echoMotion") private var motion=1
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.scenePhase) private var phase
    var body: some View {
        if !guest.badge.clean.isEmpty {
            Label(guest.badge.clean,systemImage:"sparkle").font(.caption.bold()).lineLimit(type.isAccessibilitySize ? nil : 1)
                .foregroundStyle(.white)
                .padding(.horizontal,12).padding(.vertical,7)
                .background(.black.opacity(0.55),in:Capsule())
                .background(LinearGradient(colors:[guest.accent,.white,guest.accent,.black,guest.accent],startPoint:.topLeading,endPoint:.bottomTrailing),in:Capsule())
                .overlay {
                    if live && !reduced && motion>0 && !EchoMotion.constrained && phase == .active && guest.shimmer { Glint().clipShape(Capsule()) }
                    Capsule().strokeBorder(guest.accent.opacity(0.9),lineWidth:1)
                }.accessibilityLabel("Badge " + guest.badge)
        }
    }
}

private struct Glint: View {
    @State private var shining = false
    var body: some View {
        GeometryReader { frame in
            LinearGradient(colors:[.clear,.white.opacity(0.46),.clear],startPoint:.leading,endPoint:.trailing)
                .frame(width:42,height:frame.size.height*2).rotationEffect(.degrees(20))
                .offset(x:shining ? frame.size.width+45 : -86,y:-frame.size.height*0.5)
                .animation(.easeInOut(duration:2.1).delay(1.3).repeatForever(autoreverses:false),value:shining)
        }.onAppear { shining = true }.allowsHitTesting(false)
    }
}

extension Event {
    func pass(for guest:Guest) -> Event {
        guard appearance.categories, ["VIP","Équipe","Staff","Artiste","Presse","Famille","Amis"].contains(guest.badge.clean) else {return self}
        var copy=self
        let gate=entryFields.door.map{"Porte "+$0+" · "} ?? ""
        copy.ticketLabel=gate+guest.badge.clean
        copy.ticketTint=0
        copy.appearance.accent=Identity.colors[abs(guest.tint%Identity.colors.count)]
        return copy
    }
}
struct GuestHero: View {
    let guest: Guest
    let event: Event
    var editing = false
    var compact = false
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.dynamicTypeSize) private var size
    var body: some View {
        VStack(alignment:.leading,spacing:compact ? 8 : 18) {
            if !compact {
                HStack {
                    Label(event.name,systemImage:"calendar").lineLimit(size.isAccessibilitySize ? nil : 1)
                    Spacer()
                    if editing { Text("\(guest.fieldsReady) / 3").monospacedDigit().accessibilityLabel("\(guest.fieldsReady) champs renseignés sur 3") }
                }.font(.caption.bold()).foregroundStyle(.white.opacity(0.9))
            }
            let layout = size.isAccessibilitySize && !compact ? AnyLayout(VStackLayout(alignment:.leading)) : AnyLayout(HStackLayout(spacing:16))
            layout {
                ZStack {
                    Circle().fill(.black.opacity(0.68))
                    Circle().strokeBorder(.white.opacity(0.18),lineWidth:3)
                    Circle().trim(from:0,to:editing ? Double(guest.fieldsReady)/3 : 1)
                        .stroke(guest.accent,style:StrokeStyle(lineWidth:3,lineCap:.round)).rotationEffect(.degrees(-90))
                    if let emoji = guest.emblem {
                        Text(emoji).font(compact ? .title2 : .largeTitle)
                    } else if guest.initials.isEmpty {
                        Image(systemName:"person.fill").foregroundStyle(guest.accent).font(.title2)
                    } else {
                        Text(guest.initials).font(.system(.title3,design:.rounded,weight:.bold)).minimumScaleFactor(0.7)
                            .contentTransition(.numericText()).padding(5)
                    }
                }.frame(width:compact ? 48 : 68,height:compact ? 48 : 68).accessibilityHidden(true)
                VStack(alignment:.leading,spacing:5) {
                    Text(guest.name.clean.isEmpty ? "Nouvel invité" : guest.name.clean)
                        .font(.system(compact ? .headline : .title2,design:.rounded,weight:.bold))
                        .lineLimit(size.isAccessibilitySize ? nil : 2).minimumScaleFactor(0.75).contentTransition(.interpolate)
                    Text(guest.phone.clean.isEmpty ? "Numéro à compléter" : guest.phone)
                        .font(.subheadline.monospacedDigit()).foregroundStyle(.white.opacity(0.85)).lineLimit(size.isAccessibilitySize ? nil : 1).minimumScaleFactor(0.75)
                }
                Spacer(minLength:0)
            }
            if !compact {
                ViewThatFits(in:.horizontal) {
                    HStack { status.contentTransition(.interpolate).animation(reduced ? nil : .smooth(duration:0.22),value:guest.status); Spacer(minLength:8); GuestBadge(guest:guest) }
                    VStack(alignment:.leading) { status; GuestBadge(guest:guest) }
                }
            }
        }
        .padding(compact ? 14 : 19)
        .frame(maxWidth:.infinity,alignment:.leading)
        .background {
            Landscape(event:event,live:false)
                .overlay(Color.black.opacity(0.22))
                .overlay(LinearGradient(colors:[guest.accent.opacity(0.31),.clear],startPoint:.bottomLeading,endPoint:.topTrailing))
        }
        .clipShape(RoundedRectangle(cornerRadius:24))
        .overlay { RoundedRectangle(cornerRadius:24).strokeBorder(guest.accent.opacity(0.46),lineWidth:1) }
        .animation(reduced ? nil : .smooth(duration:0.32),value:guest.status)
        .animation(reduced ? nil : .smooth(duration:0.32),value:guest.fieldsReady)
        .animation(reduced ? nil : .smooth(duration:0.32),value:guest.tint)
        .animation(reduced ? nil : .smooth(duration:0.24),value:compact)
    }
    private var status: some View {
        Label(guest.statusLabel,systemImage:guest.status == .pending ? "clock" : guest.status == .accepted ? "checkmark.seal.fill" : "xmark.circle")
            .contentTransition(.symbolEffect(.replace))
            .foregroundStyle(guest.status == .accepted ? Color.mint : guest.status == .pending ? .orange : .pink)
            .font(.caption.weight(.medium)).padding(.horizontal,10).padding(.vertical,7)
            .background(.black.opacity(0.52),in:Capsule())
    }
}

struct GuestEditor: View {
    @Environment(Desk.self) private var desk
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var size
    @State var guest: Guest
    let new: Bool
    @State private var error: String?
    @FocusState private var focus: Field?
    @AppStorage("haptics") private var haptics = true
    private enum Field { case first,last,phone,badge }

    var body: some View {
        NavigationStack {
            if let event = desk.data.events.first(where: { $0.id == guest.eventId }) {
                VStack(spacing:12) {
                    if !size.isAccessibilitySize {
                        GuestHero(guest:guest,event:event,editing:true,compact:focus != nil && focus != .badge)
                            .padding(.horizontal,18)
                    }
                    ScrollView {
                        VStack(alignment:.leading,spacing:14) {
                            if size.isAccessibilitySize { GuestHero(guest:guest,event:event,editing:true) }
                            if new && !desk.demo && event.delegation==nil {
                                NavigationLink("Choisir dans le répertoire"){
                                    AuraDirectory(choose:{first,last,phone in guest.firstName=first;guest.lastName=last;guest.phone=phone})
                                }
                            }
                            Text("Coordonnées").font(.headline).accessibilityAddTraits(.isHeader)
                            VStack(spacing:0) {
                                row("Prénom","person",.first,$guest.firstName)
                                Divider()
                                row("Nom","person.text.rectangle",.last,$guest.lastName)
                                Divider()
                                row("Téléphone","phone",.phone,$guest.phone).keyboardType(.phonePad)
                            }.padding(.horizontal,16).panel()
                            if !guest.phone.clean.isEmpty && !guest.validPhone {
                                Text("Indiquez 10 chiffres pour la France ou ajoutez l’indicatif international.").font(.footnote).foregroundStyle(.orange)
                            }
                            Text("Badge privé").font(.headline).accessibilityAddTraits(.isHeader).padding(.top,4)
                            VStack(alignment:.leading,spacing:12) {
                                row("Libellé facultatif","tag",.badge,$guest.badge)
                                    .onChange(of:guest.badge) { guest.badge = String(guest.badge.unicodeScalars.prefix(24)) }
                                ScrollView(.horizontal) {
                                    HStack {
                                        ForEach(["VIP","Équipe","Staff","Artiste","Presse","Famille","Amis"],id:\.self) { tag in
                                            Button(tag) { guest.badge = guest.badge == tag ? "" : tag; focus = nil }
                                                .font(.caption.bold()).buttonStyle(.bordered)
                                                .tint(guest.badge == tag ? guest.accent : .white).frame(minHeight:44)
                                                .accessibilityAddTraits(guest.badge == tag ? .isSelected : [])
                                        }
                                    }
                                }.scrollIndicators(.hidden)
                                LazyVGrid(columns:[GridItem(.adaptive(minimum:44),spacing:2)],spacing:4) {
                                    ForEach(Guest.swatches.indices,id:\.self) { i in
                                        Button { guest.tint = i; focus = nil } label: {
                                            Circle().fill(Guest.swatches[i].gradient).frame(width:30,height:30)
                                                .overlay { if i == guest.tint { Image(systemName:"checkmark").font(.caption.bold()).foregroundStyle(.black) } }
                                                .frame(maxWidth:.infinity,minHeight:44).contentShape(Rectangle())
                                        }.accessibilityLabel(Guest.shades[i]).accessibilityAddTraits(i == guest.tint ? .isSelected : [])
                                    }
                                }
                                Toggle("Reflet animé",isOn:$guest.shimmer).disabled(guest.badge.clean.isEmpty).tint(guest.accent)
                            }.padding(.horizontal,16).padding(.bottom,14).panel()
                            Text("Placez un emoji au début du badge pour remplacer les initiales de l’avatar. Si les catégories sont activées, les sept badges prédéfinis apparaissent sur le billet. L’entrée nécessite un billet validé.").font(.footnote).foregroundStyle(.secondary)
                            if let error { Text(error).font(.callout).foregroundStyle(.orange) }
                            Button { save() } label: {
                                Label(new ? "Ajouter aux demandes" : "Enregistrer", systemImage:"checkmark")
                                    .font(.headline).frame(maxWidth:.infinity,minHeight:42)
                            }.buttonStyle(.borderedProminent).tint(.ice).foregroundStyle(.black).disabled(guest.fieldsReady != 3 || desk.busy)
                        }.padding(.horizontal,18).padding(.bottom,20)
                    }.scrollDismissesKeyboard(.interactively)
                }.padding(.top,8).eventyPage(new ? "Ajouter un invité" : "Modifier la fiche")
                    .toolbar {
                        ToolbarItem(placement:.cancellationAction) { Button("Annuler") { dismiss() }.disabled(desk.busy) }
                        ToolbarItem(placement:.confirmationAction) {
                            Button("Enregistrer",systemImage:"checkmark") { save() }
                                .disabled(guest.fieldsReady != 3 || desk.busy)
                        }
                        ToolbarItemGroup(placement:.keyboard) { Spacer(); Button("Terminé") { focus = nil } }
                    }
                    .sensoryFeedback(.selection,trigger:guest.tint) { _,_ in haptics }
                    .sensoryFeedback(.success,trigger:guest.fieldsReady) { _,value in haptics && value == 3 }
                    .onSubmit {
                        switch focus {
                        case .first: focus = .last
                        case .last: focus = .phone
                        default: focus = nil
                        }
                    }
            } else { ContentUnavailableView("Événement indisponible",systemImage:"calendar") }
        }.interactiveDismissDisabled(desk.busy)
    }

    private func row(_ title:String,_ symbol:String,_ field:Field,_ value:Binding<String>) -> some View {
        HStack(spacing:12) {
            Image(systemName:symbol).foregroundStyle(guest.accent).frame(width:24).accessibilityHidden(true)
            TextField(title,text:value).accessibilityLabel(title).focused($focus,equals:field).textInputAutocapitalization(.words)
                .autocorrectionDisabled().submitLabel(field == .badge ? .done : .next).frame(minHeight:53)
        }
    }

    private func save() {
        guard guest.fieldsReady == 3, !desk.busy else { return }
        focus = nil
        var record = guest
        record.firstName = guest.firstName.clean
        record.lastName = guest.lastName.clean
        record.phone = guest.phone.normalizedPhone
        record.badge = guest.badge.clean
        Task {
            if await desk.change({ try await desk.source.save(record,new:new) }) {
                desk.filter = nil
                dismiss()
            } else { error = desk.message; desk.message = nil }
        }
    }
}
