import SwiftUI

struct Seating: View {
    let tables:[Post]
    let seats:[Post]
    let people:[Guest]
    let send:(String,Post)->Void
    @State private var selected:UUID?
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body: some View {
        let height = max(285, CGFloat((tables.count+2)/3)*112)
        Section("Plan de salle") {
            Text("Faites glisser une table pour la déplacer. Déposez un invité sur une table ou utilisez la liste.").font(.footnote)
            GeometryReader { geo in
                let span = max(1,geo.size.width-86)
                ZStack {
                    RoundedRectangle(cornerRadius:20).fill(Color.white.opacity(0.055))
                    ForEach(Array(tables.enumerated()),id:\.element.id) { index,t in
                        let x = t.amount == 0 ? CGFloat(index%3)/2 : CGFloat(t.amount/1000)/999
                        let y = t.amount == 0 ? CGFloat(index/3)*112/(height-92) : CGFloat(t.amount%1000)/999
                        Button { selected = t.id } label: {
                            VStack {
                                Text(t.body).lineLimit(2).minimumScaleFactor(0.69)
                                Text("\(occupants(t).reduce(0){$0+$1.seats}) pl.").monospacedDigit()
                            }.font(.caption.bold()).frame(width:80,height:80)
                             .background((selected == t.id ? LensPalette.champagne : Color.ice).opacity(0.22),in:Circle())
                             .overlay(Circle().strokeBorder(.white.opacity(0.35),style:StrokeStyle(lineWidth:3,dash:[5,9])))
                        }.buttonStyle(.plain)
                         .draggable("table-"+t.id.uuidString)
                         .dropDestination(for:String.self) { keys,_ in
                             guard let guest=people.first(where:{$0.status == .accepted && $0.id.uuidString==keys.first}) else{return false}
                             selected=t.id
                             send("add",Post(kind:"seat",body:t.body,person:guest.id))
                             return true
                         }
                         .position(x:43+span*x,y:46+(height-92)*y)
                    }
                }.contentShape(Rectangle()).dropDestination(for:String.self) { keys,p in
                    guard var t=tables.first(where:{"table-"+$0.id.uuidString==keys.first}) else{return false}
                    let x=Int(max(0,min(1,(p.x-43)/span))*999)
                    let y=Int(max(0,min(1,(p.y-46)/(height-92)))*999)
                    t.amount=max(1,x*1000+y)
                    send("move",t)
                    return true
                }
                .animation(reduced ? nil:.smooth(duration:0.28),value:tables.map(\.amount))
            }.frame(height:height)
            if let t=tables.first(where:{$0.id==selected}) {
                Text(t.body).font(.headline)
                ForEach(occupants(t)) { g in Text(g.name).draggable(g.id.uuidString) }
            }
        }
    }
    private func occupants(_ table:Post)->[Guest] {
        let ids=Set(seats.filter{$0.body==table.body}.compactMap(\.person))
        return people.filter{ids.contains($0.id) && $0.status == .accepted}
    }
}
