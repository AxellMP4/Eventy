import SwiftUI
import PhotosUI
import UniformTypeIdentifiers
import CoreText

struct PulseLayer:Codable,Hashable,Identifiable {
    var id=UUID()
    var text="✦"
    var image:String?
    var ink:String?
    var shade:Double?
    var x=0.5,y=0.5,angle=0.0,scale=1.0
}
struct Composition:Codable,Hashable {
    var opening:String?
    var layers:[PulseLayer]=[]
    var tint=0
    var sparks=false
    var dress="",video="",zones="",thanks="",font=""
    static let colors=["000000","8e72ff","57ebdb","ff8478","e9bb78"]
}
struct PulseArtwork:View {
    let model:Composition
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var glowing=false
    private func font(_ h:Double)->Font {
        if !model.font.isEmpty,let data=Data(base64Encoded:model.font),let provider=CGDataProvider(data:data as CFData),let f=CGFont(provider) {
            return Font(CTFontCreateWithGraphicsFont(f,h,nil,nil))
        }
        return .system(size:h,weight:.bold,design:.rounded)
    }
    var body:some View {
        GeometryReader { geo in
            if model.tint>0 && model.tint<Composition.colors.count {
                LinearGradient(colors:[.clear,Color(ticketRGB:Composition.colors[model.tint]).opacity(0.42)],startPoint:.bottomLeading,endPoint:.topTrailing)
            }
            if model.sparks {
                Canvas {ctx,size in
                    for i in 1...38 {
                        let p=CGPoint(x:size.width*CGFloat(i*67%103)/103,y:size.height*CGFloat(i*23%89)/89)
                        ctx.fill(Path(ellipseIn:CGRect(origin:p,size:CGSize(width:CGFloat(i%3+1),height:CGFloat(i%3+1)))),with:.color(.white.opacity(0.75)))
                    }
                }.opacity(glowing ? 1:0.4).offset(y:glowing ? -5:4)
                    .animation(reduced ? nil:.easeInOut(duration:2.7).repeatForever(),value:glowing)
                    .onAppear{glowing=true}
            }
            ForEach(model.layers){item in
                Group {
                    if let code=item.image, let data=Data(base64Encoded:code),let picture=UIImage(data:data) {
                        Image(uiImage:picture).resizable().scaledToFit().frame(height:geo.size.height*0.32*item.scale)
                    } else {
                        Text(item.text).font(font(geo.size.height*0.13*item.scale)).foregroundStyle(Color(ticketRGB:item.ink ?? "ffffff")).lineLimit(1)
                    }
                }.rotationEffect(.degrees(item.angle)).shadow(radius:item.shade ?? 2)
                    .position(x:geo.size.width*item.x,y:geo.size.height*item.y)
            }
        }.clipped().allowsHitTesting(false).accessibilityHidden(true)
    }
}
struct LayerStudio:View {
    @Binding var event:Event
    @State private var index=0
    @State private var ratio=0
    @State private var image:PhotosPickerItem?
    @State private var cut=false
    @State private var startScale:Double?
    @State private var startAngle:Double?
    @State private var startPoint:CGPoint?
    @State private var importing=false
    @State private var error=""
    @AppStorage("pulseSnapshots") var library=Data()
    var binding:Binding<Composition> {Binding(get:{event.appearance.pulse ?? Composition()},set:{event.appearance.pulse=$0})}
    var model:Composition {binding.wrappedValue}
    var versions:[String:[Identity]] {(try? JSONDecoder().decode([String:[Identity]].self,from:library)) ?? [:]}
    var key:String {event.id.uuidString}
    func snap(_ value:CGFloat)->Double {abs(value-0.5)<0.035 ? 0.5:min(0.95,max(0.05,value))}
    var body:some View {
        Form {
            Section {
                Picker("Format",selection:$ratio){Text("Billet").tag(0);Text("Mobile").tag(1);Text("Écran").tag(2)}.pickerStyle(.segmented)
                GeometryReader { geo in
                    Landscape(event:event).overlay(BrandMark(identity:event.appearance))
                        .overlay {if model.layers.indices.contains(index) {
                            StudioGuides(layer:model.layers[index])
                            Circle().strokeBorder(.white.opacity(0.8),lineWidth:1).frame(width:36,height:36)
                                .position(x:geo.size.width*model.layers[index].x,y:geo.size.height*model.layers[index].y)
                        }}
                        .clipShape(RoundedRectangle(cornerRadius:20)).contentShape(Rectangle())
                        .gesture(DragGesture(minimumDistance:3).onChanged{v in
                            var next=model
                            guard next.layers.indices.contains(index) else{return}
                            let point=startPoint ?? CGPoint(x:next.layers[index].x,y:next.layers[index].y)
                            startPoint=point
                            next.layers[index].x=snap(point.x+v.translation.width/max(1,geo.size.width))
                            next.layers[index].y=snap(point.y+v.translation.height/max(1,geo.size.height))
                            binding.wrappedValue=next
                        }.onEnded{_ in startPoint=nil})
                        .simultaneousGesture(MagnifyGesture().onChanged{v in
                            guard model.layers.indices.contains(index) else{return}
                            let origin=startScale ?? model.layers[index].scale
                            startScale=origin
                            binding.layers[index].scale.wrappedValue=min(3,max(0.4,origin*v.magnification))
                        }.onEnded{_ in startScale=nil})
                        .simultaneousGesture(RotateGesture().onChanged{v in
                            guard model.layers.indices.contains(index) else{return}
                            let origin=startAngle ?? model.layers[index].angle
                            startAngle=origin
                            let angle=min(180,max(-180,origin+v.rotation.degrees))
                            let step=(angle/45).rounded()*45
                            binding.layers[index].angle.wrappedValue=abs(angle-step)<4 ? step:angle
                        }.onEnded{_ in startAngle=nil})
                }.aspectRatio([2.32,0.82,1.77][ratio],contentMode:.fit)
                Text("Glissez le calque sélectionné. Les axes du centre attirent le texte.").font(.caption)
                Picker("Dégradé",selection:binding.tint){ForEach(0..<5,id:\.self){Text(["Aucun","Iris","Lagon","Corail","Ambre"][$0]).tag($0)}}
                Toggle("Poussière d’étoiles",isOn:binding.sparks)
            }
            Section("Calques · du fond vers l’avant") {
                ForEach(model.layers.indices,id:\.self){i in
                    Button {index=i} label:{Label(model.layers[i].text,systemImage:i==index ? "checkmark.circle.fill":"circle")}
                }
                Toggle("Détourer le sujet sur l’appareil",isOn:$cut)
                PhotosPicker(selection:$image,matching:.images){Label("Importer une image",systemImage:"photo.badge.plus")}.disabled(model.layers.count>=6)
                Button("Ajouter un calque"){index=model.layers.count;binding.layers.wrappedValue.append(PulseLayer())}.disabled(model.layers.count>=6)
                if model.layers.indices.contains(index) {controls}
            }
            Section("Police des calques") {
                Button("Importer une police"){importing=true}
                if !model.font.isEmpty {Button("Police système"){binding.font.wrappedValue=""}}
                Text("TTF ou OTF de 65 Ko maximum. Utilisez une police autorisée pour la diffusion sur le site.").font(.caption)
                if !error.isEmpty {Text(error).foregroundStyle(.orange)}
            }
            Section("Site des invités") {
                Picker("Ouverture du site",selection:Binding(get:{model.opening ?? "Enveloppe"},set:{binding.wrappedValue.opening=$0})) {
                    ForEach(["Enveloppe","Rideau","Éclipse"],id:\.self) { Text($0) }
                }
                Text("Pour placer une zone sur le plan, écrivez par exemple « Bar · Terrasse @70,30 » (position en pourcentage).").font(.caption)
                TextField("Tenue conseillée",text:binding.dress)
                TextField("Lien HTTPS de la vidéo",text:binding.video)
                TextField("Plan · une zone par ligne",text:binding.zones,axis:.vertical)
                TextField("Remerciement",text:binding.thanks,axis:.vertical)
            }
            Section("Versions locales de l’identité") {
                Button("Mémoriser cette version") {
                    var all=versions
                    all[key]=Array(([event.appearance]+(all[key] ?? [])).prefix(5))
                    library=(try? JSONEncoder().encode(all)) ?? library
                }
                ForEach(Array((versions[key] ?? []).enumerated()),id:\.offset){i,v in
                    Button("Restaurer · "+v.theme+" · V"+String((versions[key]?.count ?? 0)-i)){index=0;event.appearance=v}
                }
                PasteButton(payloadType:String.self){payloads in
                    guard let first=payloads.first,first.utf8.count<=12000,
                          let layers=try? JSONDecoder().decode([PulseLayer].self,from:Data(first.utf8)),
                          layers.count<=6,Set(layers.map(\.id)).count==layers.count,
                          layers.allSatisfy({(0...1).contains($0.x) && (0...1).contains($0.y) && (0.4...3).contains($0.scale) && (-180...180).contains($0.angle) && $0.text.count<=28 && $0.image==nil && (0...12).contains($0.shade ?? 2)})
                    else{error="Calques incompatibles.";return}
                    index=0;binding.layers.wrappedValue=layers;error=""
                }
                Text("Coller remplace les calques du brouillon par les calques partagés.").font(.caption)
                if let payload=try? JSONEncoder().encode(model.layers.filter{$0.image==nil}),let value=String(data:payload,encoding:.utf8){
                    ShareLink(item:value){Label("Partager les calques texte",systemImage:"square.and.arrow.up")}
                }
            }
        }.navigationTitle("Studio Pro")
        .task(id:image) {
            guard let item=image else{return}
            do {
                guard let data=try await item.loadTransferable(type:Data.self) else{return}
                let mask=cut
                let encoded=try await Task.detached(priority:.userInitiated){try StudioImage.prepare(data,cut:mask)}.value
                guard !Task.isCancelled,model.layers.count<6 else{return}
                var look=event.appearance
                var next=model
                next.layers.append(PulseLayer(text:"Photo",image:encoded))
                look.pulse=next
                guard try JSONEncoder().encode(look).count<188000 else{error="Identité trop lourde. Retirez une image ou la police.";return}
                index=next.layers.count-1;event.appearance=look;error=""
            } catch {self.error="Import impossible. Essayez sans détourage ou avec une image plus petite."}
        }
        .fileImporter(isPresented:$importing,allowedContentTypes:[.font]) {result in
            do {
                let url=try result.get()
                guard url.startAccessingSecurityScopedResource() else{throw CocoaError(.fileReadNoPermission)}
                defer{url.stopAccessingSecurityScopedResource()}
                let data=try Data(contentsOf:url,options:.mappedIfSafe)
                guard data.count<=65000,let provider=CGDataProvider(data:data as CFData),CGFont(provider) != nil else{throw CocoaError(.fileReadCorruptFile)}
                binding.font.wrappedValue=data.base64EncodedString();error=""
            }catch{self.error="Police trop lourde ou incompatible."}
        }
    }
    @ViewBuilder private var controls:some View {
        let l=binding.layers[index]
        TextField("Texte",text:l.text).onChange(of:l.text.wrappedValue){_,v in l.text.wrappedValue=String(v.prefix(28))}
        if model.layers[index].image==nil {
            ColorPicker("Couleur et pipette",selection:Binding(get:{Color(ticketRGB:model.layers[index].ink ?? "ffffff")},set:{ color in
                var r:CGFloat=0,g:CGFloat=0,b:CGFloat=0,a:CGFloat=0
                if UIColor(color).getRed(&r,green:&g,blue:&b,alpha:&a) {
                    l.ink.wrappedValue=String(format:"%02x%02x%02x",Int(r*255),Int(g*255),Int(b*255))
                }
            }),supportsOpacity:false)
        }
        LabeledContent("Ombre"){Slider(value:Binding(get:{l.shade.wrappedValue ?? 2},set:{l.shade.wrappedValue=$0}),in:0...12)}
        LabeledContent("Rotation"){Slider(value:l.angle,in:-180...180)}
        LabeledContent("Taille"){Slider(value:l.scale,in:0.4...3)}
        Button("Passer au premier plan"){
            var layers=model.layers;let selected=layers.remove(at:index);layers.append(selected)
            index=layers.count-1;binding.layers.wrappedValue=layers
        }
        Button("Retirer",role:.destructive){let i=index;index=0;binding.layers.wrappedValue.remove(at:i)}
    }
}
