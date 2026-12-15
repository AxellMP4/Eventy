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
    @State private var opened = false
    @State private var add:Guest?
    @State private var create = false
    @State private var template:Event?
    @AppStorage("portal") private var portal = Supabase.portalURL
    @AppStorage("homeOrder") private var order = "Places,Site,Évolution"
    @State private var layout = false
    var body: some View {
        VStack(spacing:12) {
            ZStack(alignment:.topTrailing) {
                Button { opened = true } label: {
                    EventHero(event:event,localSky:true).overlay(alignment:.topTrailing) {
                        if event.startsAt > .now && event.published {
                            Text(event.startsAt,style:.relative).font(.caption.bold().monospacedDigit())
                                .lineLimit(1).padding(7).background(.black.opacity(0.55),in:Capsule())
                                .padding(.trailing,61).padding(.top,14).frame(maxWidth:200,alignment:.trailing)
                        }
                    }
                }.buttonStyle(AuraPress()).origin(transition).accessibilityHint("Voir en plein écran")
                Button(action:edit) {
                    Image(systemName:"slider.horizontal.3").frame(width:44,height:44).liquid(ambiance.color(event).opacity(0.14+scrollTint*0.26))
                }.accessibilityLabel("Modifier l’événement").padding(8)
            }.id(event.id).transition(reduced ? .opacity : .asymmetric(insertion:.move(edge:.trailing).combined(with:.opacity),removal:.move(edge:.leading).combined(with:.opacity)))
            .onGeometryChange(for:CGFloat.self) { g in
                (max(0,min(1,-g.frame(in:.scrollView).minY/130))*16).rounded()/16
            } action: { scrollTint = reduced ? 0 : $0 }
            EclipseStrip(event:event).id(event.id)
            HStack(spacing:10) {
                Menu {
                    Button("Ajouter un invité",systemImage:"person.badge.plus") { add = Guest(eventId:event.id) }
                    Button("Nouvel événement",systemImage:"calendar.badge.plus") { create = true }
                    Button("Réutiliser ce modèle",systemImage:"doc.on.doc") { template = event.draftCopy() }
                    if !desk.demo,let link = event.invitationURL(portal:portal) {
                        ShareLink(item:link,label:{Label("Partager l’invitation",systemImage:"square.and.arrow.up")})
                    }
                    Button("Organiser l’accueil",systemImage:"rectangle.3.group") { layout = true }
                } label: { Image(systemName:"plus").font(.headline).frame(width:44,height:44).liquid(event.passInk.opacity(0.16)) }
                .accessibilityLabel("Créer, inviter et organiser")
                ScrollView(.horizontal,showsIndicators:false) {
                    HStack(spacing:8) {
                        ForEach(desk.data.events.filter { !$0.archived || $0.id == event.id }) { item in
                            Button { withAnimation(reduced ? nil : .smooth(duration:0.28)) { desk.select(item.id) } } label: {
                                HStack(spacing:7) {
                                    Landscape(event:item,live:false).frame(width:28,height:28).clipShape(Circle())
                                    Text(item.name).font(.caption.bold()).lineLimit(1)
                                }.padding(.leading,7).padding(.trailing,14).frame(height:44)
                                .background(.white.opacity(item.id == event.id ? 0.16 : 0.045),in:Capsule())
                            }.buttonStyle(.plain).accessibilityAddTraits(item.id == event.id ? .isSelected : [])
                        }
                    }
                }
                Button { desk.filter = .accepted;desk.tab = 2 } label: {
                    HStack(spacing:-9) {
                        ForEach(desk.people.filter{$0.status == .accepted}.prefix(3)) { g in
                            Text(g.initials).font(.caption2.bold()).frame(width:32,height:32)
                                .background(g.accent.mixDark,in:Circle()).overlay(Circle().stroke(.black,lineWidth:1))
                        }
                    }.frame(minHeight:44)
                }.accessibilityLabel("Invités acceptés")
            }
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
                    let names = order.components(separatedBy:",")
                    ForEach(names,id:\.self) { Text($0) }.onMove { from,to in
                        var next = names;next.move(fromOffsets:from,toOffset:to);order = next.joined(separator:",")
                    }
                }.environment(\.editMode,.constant(.active)).navigationTitle("Ordre des cartes")
                 .toolbar { Button("Terminé") { layout=false } }
            }.presentationDetents([.medium,.large])
        }
    }
}
private extension Color {
    var mixDark: some ShapeStyle { LinearGradient(colors:[self.opacity(0.57),.black],startPoint:.topLeading,endPoint:.bottomTrailing) }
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
