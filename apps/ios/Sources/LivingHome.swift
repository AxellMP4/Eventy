import SwiftUI

extension View {
    @ViewBuilder func floatingTabs() -> some View {
        if #available(iOS 26, *) { tabBarMinimizeBehavior(.onScrollDown) } else { self }
    }
    @ViewBuilder func liquid(_ tint: Color = .clear) -> some View {
        if #available(iOS 26, *) { glassEffect(.regular.tint(tint).interactive(),in:.capsule) }
        else { background(.thinMaterial,in:Capsule()) }
    }
    @ViewBuilder func origin(_ ns:Namespace.ID) -> some View {
        if #available(iOS 18, *) { matchedTransitionSource(id:"origin",in:ns) } else { self }
    }
    @ViewBuilder func expand(_ ns:Namespace.ID) -> some View {
        if #available(iOS 18, *) { navigationTransition(.zoom(sourceID:"origin",in:ns)) } else { self }
    }
}

struct LivingHome: View {
    @Environment(Desk.self) private var desk
    @Environment(\.accessibilityReduceMotion) private var reduced
    let event:Event
    let edit:()->Void
    @Namespace private var transition
    @AppStorage("ambiance") private var ambiance = Ambiance.automatic
    @AppStorage("haptics") private var haptics = true
    @State private var scrollTint:CGFloat=0
    @AppStorage("echoMinimal") private var minimal = false
    @AppStorage("echoMotion") private var motion = 1
    @State private var page: UUID?
    private var pages:[Event] {
        desk.data.events.filter { $0.id == event.id || (!$0.archived && $0.delegation == nil) }
    }
    @State private var opened = false
    @State private var add:Guest?
    @State private var create = false
    @State private var template:Event?
    @AppStorage("portal") private var portal = Supabase.portalURL
    @AppStorage("homeOrder") private var order = HomeArea.defaultOrder
    @State private var layout = false
    private func advance(_ offset:Int) {
        guard let index=pages.firstIndex(where:{$0.id==event.id}) else {return}
        withAnimation(reduced || motion==0 ? nil : .smooth(duration:0.28)) {
            page=pages[(index+offset+pages.count)%pages.count].id
        }
    }
    var body: some View {
        let depth = reduced || EchoMotion.constrained ? 0 : motion
        VStack(spacing:12) {
            ZStack(alignment:.topTrailing) {
                ScrollView(.horizontal) {
                    LazyHStack(spacing:0) {
                        ForEach(pages) { item in
                            Button {
                                if item.id == event.id { opened = true }
                                else { desk.select(item.id) }
                            } label: {
                                EventHero(event:item,localSky:item.id == event.id)
                            }.buttonStyle(AuraPress())
                            .containerRelativeFrame(.horizontal)
                            .scrollTransition(.interactive, axis:.horizontal) { view, phase in
                                view.scaleEffect(depth == 0 ? 1 : 1-abs(phase.value)*0.07)
                                    .rotation3DEffect(.degrees(depth < 2 ? 0 : phase.value * -9),axis:(0,1,0))
                                    .opacity(1-abs(phase.value)*0.24)
                            }.id(item.id)
                        }
                    }.scrollTargetLayout()
                }.scrollIndicators(.hidden).scrollTargetBehavior(.paging)
                .scrollPosition(id:$page)
                .onAppear {page=event.id}
                .onChange(of:event.id) {page=event.id}
                .task(id:page) {
                    guard let page, page != event.id else {return}
                    do {try await Task.sleep(for:.milliseconds(290))} catch {return}
                    if desk.tab == 0 && pages.contains(where:{$0.id==page}) {desk.select(page)}
                }.origin(transition)
                HStack(spacing: 6) {
                    Menu {
                        Button("Ajouter un invité",systemImage:"person.badge.plus") { add = Guest(eventId:event.id) }
                        Button("Nouvel événement",systemImage:"calendar.badge.plus") { create = true }
                        Button("Réutiliser ce modèle",systemImage:"doc.on.doc") { template = event.draftCopy() }
                        if !desk.demo,let link = event.invitationURL(portal:portal) {
                            ShareLink(item:link,label:{Label("Partager l’invitation",systemImage:"square.and.arrow.up")})
                        }
                        Toggle("Accueil minimal",isOn:$minimal)
                        Button("Organiser l’accueil",systemImage:"rectangle.3.group") { layout = true }
                    } label: { Image(systemName:"plus").font(.headline).frame(width:44,height:44).liquid(event.passInk.opacity(0.16)) }
                    .accessibilityLabel("Créer, inviter et organiser")
                    Button(action:edit) {
                        Image(systemName:"slider.horizontal.3").frame(width:44,height:44).liquid(ambiance.color(event).opacity(0.14+scrollTint*0.26))
                    }.accessibilityLabel("Modifier l’événement")
                }.padding(8)
            }
            .onGeometryChange(for:CGFloat.self) { g in
                (max(0,min(1,-g.frame(in:.scrollView).minY/130))*16).rounded()/16
            } action: { scrollTint = reduced ? 0 : $0 }
            if pages.count>1 {
                HStack(spacing:12) {
                    Button("Précédent",systemImage:"chevron.left"){advance(-1)}
                    Text("\((pages.firstIndex(where:{$0.id==event.id}) ?? 0)+1) / \(pages.count)").monospacedDigit()
                    Button("Suivant",systemImage:"chevron.right"){advance(1)}
                }.labelStyle(.iconOnly).font(.caption.bold()).padding(.horizontal,16).frame(height:44).liquid(event.passInk.opacity(0.13))
            }
            if !minimal { EclipseStrip(event:event).id(event.id) }
        }
        .sensoryFeedback(.impact(weight:.light),trigger:opened) { _,v in v && haptics }
        .sensoryFeedback(.selection,trigger:event.id) { _,_ in haptics }
        .fullScreenCover(isPresented:$opened) {
            ZStack {
                Panorama(event:event).ignoresSafeArea()
                VStack { HStack { Spacer();Button("Fermer",systemImage:"xmark") { opened=false }.labelStyle(.iconOnly).frame(width:44,height:44).liquid() }
                    Spacer()
                    Text(event.name).font(.largeTitle.bold())
                    Text(event.ticketDates).font(.headline)
                    Text(event.venue)
                    HStack {
                        Button("Invités",systemImage:"person.2") { opened=false;desk.filter=nil;desk.tab=2 }.padding().liquid()
                        if event.canScan { Button("Scanner",systemImage:"qrcode.viewfinder") { opened=false;desk.tab=3 }.padding().liquid() }
                    }
                }.padding(24)
            }.expand(transition)
        }
        .sheet(item:$add) { GuestEditor(guest:$0,new:true) }
        .sheet(isPresented:$create) { EventEditor(event:Event(),new:true) }
        .sheet(item:$template) { EventEditor(event:$0,new:true) }
        .sheet(isPresented:$layout) {
            NavigationStack {
                List {
                    let names = HomeArea.ordered(order)
                    ForEach(names) { area in Label(area.title, systemImage:area.symbol) }.onMove { from,to in
                        var next = names;next.move(fromOffsets:from,toOffset:to);order = next.map(\.rawValue).joined(separator:",")
                    }
                }.environment(\.editMode,.constant(.active)).navigationTitle("Ordre des espaces")
                 .toolbar { Button("Terminé") { layout=false } }
            }.presentationDetents([.medium,.large])
        }
    }
}
struct DayLight: View {
    let event:Event
    var body:some View {
        TimelineView(.periodic(from:.now,by:60)) { context in
            let h = Calendar.current.component(.hour,from:context.date)
            let live = event.canScan && event.startsAt <= context.date
            let done = event.archived || event.endsAt <= context.date
            let color:Color = done ? .brown : live ? event.passInk : h < 6 || h >= 21 ? .indigo : h < 10 ? .pink : h < 17 ? .cyan : .orange
            let x = Double((h+6)%12)/12
            RadialGradient(colors:[color.opacity(0.24),.clear],center:UnitPoint(x:x,y:0.18),startRadius:0,endRadius:410)
                .overlay(alignment:.top) {
                    Image(systemName:h < 6 || h >= 20 ? "moon.stars.fill" : "sun.max.fill")
                        .foregroundStyle(color).opacity(0.48).padding(22)
                        .frame(maxWidth:.infinity,alignment:h < 12 ? .leading : .trailing)
                }
        }.accessibilityHidden(true).allowsHitTesting(false)
    }
}
