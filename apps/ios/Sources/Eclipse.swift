import SwiftUI
import VisionKit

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
    @Namespace private var glass
    let event:Event
    private var names:[String] {["Avant","Pendant","Après"]}
    var body:some View {
        TimelineView(.periodic(from:.now,by:30)){clock in
            let actual=EclipsePhase(event,clock.date)
            let current=EclipsePhase(rawValue:selected ?? actual.rawValue) ?? actual
            VStack(alignment:.leading,spacing:13){
                HStack(spacing:0){
                    ForEach(0..<3,id:\.self){index in
                        Button{choose(index,actual.rawValue)}label:{
                            Text(names[index]).font(.subheadline.weight(.semibold))
                                .frame(maxWidth:.infinity,minHeight:44)
                                .background{if index==current.rawValue {
                                    Capsule().fill(current.color.opacity(0.26))
                                        .overlay{Capsule().strokeBorder(.white.opacity(0.25))}
                                        .matchedGeometryEffect(id:"phase",in:glass)
                                }}
                        }.buttonStyle(AuraPress()).accessibilityAddTraits(index==current.rawValue ? .isSelected:[])
                    }
                }.padding(3).liquid()
                .overlay{GeometryReader{geo in Color.clear.contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance:12).onEnded{v in
                        if abs(v.translation.width)>abs(v.translation.height) {choose(max(0,min(2,Int(v.location.x/max(1,geo.size.width)*3))),actual.rawValue)}
                    }).onTapGesture{p in choose(max(0,min(2,Int(p.x/max(1,geo.size.width)*3))),actual.rawValue)}.accessibilityHidden(true)
                }}
                HStack {
                    VStack(alignment:.leading,spacing:4){
                        Text((current == actual ? "":"Aperçu · ")+current.title).font(.caption.bold()).foregroundStyle(current.color)
                        Text(summary(current)).font(.subheadline.weight(.medium)).contentTransition(.numericText())
                    }.id(current.rawValue).transition(.opacity)
                    Spacer()
                    Button {open(current)} label:{
                        Label(["Invités","Scanner","Bilan"][current.rawValue],systemImage:["person.2","qrcode.viewfinder","chart.bar"][current.rawValue]).font(.caption.bold()).padding(.horizontal,13).frame(minHeight:44).liquid(current.color.opacity(0.18))
                    }.buttonStyle(AuraPress())
                }.padding(.horizontal,5)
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
        case .live:return "\(guests.filter{$0.usedAt != nil}.count) billets présentés"
        case .after:return "\(guests.filter{$0.usedAt == nil}.count) billets non présentés"
        }
    }
    private func open(_ phase:EclipsePhase) {
        switch phase {case .before:desk.filter = .pending;desk.tab=2
        case .live:desk.tab=3
        case .after:desk.scansOnly=false;desk.tab=4}
    }
}

@MainActor final class FocusFrame {
    private let line=CAShapeLayer()
    func trace(_ items:[RecognizedItem],in scanner:DataScannerViewController){
        guard let item=items.first,items.count==1 else{line.removeFromSuperlayer();return}
        let b=item.bounds
        let path=UIBezierPath()
        path.move(to:b.topLeft)
        for p in [b.topRight,b.bottomRight,b.bottomLeft]{path.addLine(to:p)}
        path.close()
        if line.superlayer == nil {
            line.strokeColor=UIColor(LensPalette.champagne).cgColor
            line.fillColor=UIColor(LensPalette.champagne).withAlphaComponent(0.1).cgColor
            line.lineWidth=3;line.lineJoin = .round
            scanner.overlayContainerView.layer.addSublayer(line)
        }
        let old=line.presentation()?.path ?? line.path
        line.path=path.cgPath
        if let old,!UIAccessibility.isReduceMotionEnabled {
            let ease=CABasicAnimation(keyPath:"path");ease.fromValue=old;ease.toValue=path.cgPath;ease.duration=0.11
            line.add(ease,forKey:"focus")
        }
    }
}
