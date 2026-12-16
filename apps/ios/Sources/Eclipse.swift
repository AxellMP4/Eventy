import SwiftUI


enum EclipsePhase:Int {
    case before,live,after
    init(_ event:Event,_ now:Date) { self=now>=event.endsAt ? .after:now<event.startsAt ? .before:.live }
    var color:Color {switch self{case .before:Color(ticketRGB:"ffae7a");case .live:Color(ticketRGB:"a58aff");case .after:Color(ticketRGB:"ffcee3")}}
    var title:String {switch self{case .before:"Préparation";case .live:"En direct";case .after:"Souvenirs"}}
}

struct EclipseLight:View {
    let event:Event
    var body:some View {
        TimelineView(.periodic(from:.now,by:30)){ clock in
            let phase=EclipsePhase(event,clock.date)
            LinearGradient(colors:[phase.color.opacity(0.06),phase.color.opacity(0.32),.clear],startPoint:.topLeading,endPoint:.bottomTrailing)
                .blendMode(.screen).allowsHitTesting(false)
        }.accessibilityHidden(true)
    }
}

struct EclipseStrip:View {
    @Environment(Desk.self) private var desk
    @Environment(\.accessibilityReduceMotion) private var reduced
    @AppStorage("haptics") private var feedback=true
    @State private var selected:Int?
    @Environment(\.dynamicTypeSize) private var type
    let event:Event
    private let names = ["Avant","Pendant","Après"]

    var body:some View {
        TimelineView(.periodic(from:.now,by:30)) { clock in
            let actual = EclipsePhase(event,clock.date)
            let current = EclipsePhase(rawValue:selected ?? actual.rawValue) ?? actual
            let selection = Binding(get:{current.rawValue},set:{choose($0,actual.rawValue)})
            VStack(alignment:.leading,spacing:12) {
                Picker("Moment de l’événement",selection:selection) {
                    ForEach(names.indices,id:\.self){index in Text(names[index]).tag(index)}
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("home.moment")

                let layout = type >= .xxLarge
                    ? AnyLayout(VStackLayout(alignment:.leading, spacing:10))
                    : AnyLayout(HStackLayout(alignment:.center, spacing:12))
                layout {
                    VStack(alignment:.leading,spacing:4) {
                        Text((current == actual ? "":"Aperçu · ")+current.title)
                            .font(.caption.bold()).foregroundStyle(current.color)
                        Text(summary(current)).font(.subheadline.weight(.medium))
                            .contentTransition(.numericText())
                    }.frame(maxWidth:.infinity,alignment:.leading)
                        .fixedSize(horizontal:false,vertical:true)
                    let canOpenScanner = current != .live || event.canScan
                    Button { open(current) } label:{
                        Label(["Invités","Scanner","Bilan"][current.rawValue],
                              systemImage:["person.2","qrcode.viewfinder","chart.bar"][current.rawValue])
                            .font(.subheadline.bold()).padding(.horizontal,15)
                            .frame(minHeight:44).liquid(current.color.opacity(0.18)).contentShape(Capsule())
                    }.buttonStyle(AuraPress()).fixedSize(horizontal:true,vertical:true)
                        .accessibilityIdentifier("home.phase.\(current.rawValue)")
                        .disabled(!canOpenScanner)
                }
                if current == .live && !event.canScan {
                    Text("Le scanner est disponible pour un événement publié et non terminé.").font(.footnote).foregroundStyle(.secondary)
                }
            }.foregroundStyle(.white)
            .onChange(of:actual.rawValue){selected=nil}
        }
    }
    private func choose(_ index:Int,_ actual:Int) {
        guard (selected ?? actual) != index else{return}
        if feedback {UISelectionFeedbackGenerator().selectionChanged()}
        withAnimation(reduced ? nil:.spring(duration:0.39,bounce:0.2)){selected=index==actual ? nil:index}
    }
    private func summary(_ phase:EclipsePhase)->String {
        let guests=desk.people.filter{$0.status == .accepted && !$0.absent}
        switch phase {
        case .before:return "\(desk.count(.pending)) en attente · \(guests.count) acceptés"
        case .live:
            let count=guests.filter{$0.usedAt != nil}.count
            return count==1 ? "1 billet présenté" : "\(count) billets présentés"
        case .after:
            let count=guests.filter{$0.usedAt == nil}.count
            return count==1 ? "1 billet non présenté" : "\(count) billets non présentés"
        }
    }
    private func open(_ phase:EclipsePhase) {
        switch phase {case .before:desk.filter = .pending;desk.tab=2
        case .live:desk.tab=3
        case .after:desk.scansOnly=false;desk.tab=4}
    }
}
