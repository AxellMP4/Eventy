import SwiftUI
import PhotosUI
import CoreImage

struct Identity:Codable,Hashable {
    var echo:EchoSettings?
    var pulse:Composition?
    var glaze:[String]?
    var theme = "Midnight"
    var material = "Original"
    var typeface = "Arrondie"
    var accent = ""
    var logo = ""
    var sticker = ""
    var signature = ""
    var music = ""
    var button = "Capsule"
    var x = 0.12
    var y = 0.18
    var light = 0.5
    var texture = 0.35
    var categories = false
    var location = ""
    static let themes = ["Midnight","Riviera","Botanical","Champagne","Festival","Polaroid","Cinema","Editorial","Nordic","Neon"]
    static let finishes = ["Original","Aurora","Titanium","Pearl","Carbon","Gold Edition","Frosted Glass","Prism","Vintage","Obsidian","Chrome","Liquid Metal", "Diamond", "Satin Gold", "Black Card", "Frost", "Pearlescent", "Carbon", "Polaroid", "Aurora polaire", "Solar", "Vinyl", "Velvet","Platine","Or rose","Argent liquide","Opale","Chrome noir","Papier gaufré","Métal brossé","Titane","Nacre","Obsidienne","Cristal"]
    static let colors = ["acdcff","88eed8","c3e6ab","ffd39d","ff9bc4","ffdab8","ffaf98","f1e7da","bfe3ef","a9ffa6"]
    static let materials = ["ffffff","63ffd6","bac7d6","ffe2fd","586379","ffd284","d5faff","fa91ff","eebd8a","8973cc","cadbff","d2ecff", "dfdeff", "f6c577", "44414d", "ddf1ff", "ffd9ef", "676780", "fcdfa7", "8ce7ce", "ff9e59", "bb9dff", "a55281","e3eff7","ffb2a1","e0edff","e4faff","8f87aa","f5e1c4","ccd5de","909ab3","ffe6ef","534c71","beeeff"]
    var paint:Color { Color(ticketRGB: Self.materials[Self.finishes.firstIndex(of:material) ?? 0]) }
    var design:Font.Design {
        switch typeface { case "Éditoriale": .serif
        case "Technique": .monospaced
        case "Classique": .default
        default: .rounded }
    }
}

extension Event {
    var appearance:Identity {
        get { look ?? Identity() }
        set { look = newValue }
    }
    var identityColor: Color { appearance.accent.isEmpty ? passInk : Color(ticketRGB:appearance.accent) }
}

struct BrandMark: View {
    let identity:Identity
    var body:some View {
        GeometryReader { geo in
            if let pulse=identity.pulse {PulseArtwork(model:pulse)}
            HStack(spacing:4) {
                if let data = Data(base64Encoded:identity.logo),let image=UIImage(data:data) {
                    Image(uiImage:image).resizable().scaledToFit().clipShape(RoundedRectangle(cornerRadius:6))
                }
                if !identity.sticker.isEmpty { Text(identity.sticker).font(.system(size:geo.size.height*0.14)) }
            }.frame(width:geo.size.width*0.18,height:geo.size.height*0.2)
                .position(x:geo.size.width*identity.x,y:geo.size.height*identity.y)
        }.allowsHitTesting(false)
    }
}

struct Skin:View {
    let look:Identity
    let shift:CGSize
    var body:some View {
        if look.material != "Original" {
            Canvas { context,size in
                let color = look.paint
                let index = Identity.finishes.firstIndex(of:look.material) ?? 0
                let x = size.width*(0.5+shift.width*0.35)
                let end = CGPoint(x:x+size.width*0.38,y:size.height*(0.3+shift.height*0.23))
                let layer = Path(CGRect(origin:.zero,size:size))
                let shades:[Color] = [1,7,11,16,19,20,26,31,33].contains(index) ? [.purple,color,.cyan,.pink,.indigo] : [.black,color,.white,color,.black]
                context.opacity = 0.14+look.light*0.34
                context.fill(layer,with:.linearGradient(Gradient(colors:shades),startPoint:CGPoint(x:x-size.width*0.36,y:0),endPoint:end))
                context.opacity = look.texture * 0.32
                var grain = Path()
                for n in 0..<90 {
                    let t = CGFloat(n)/90
                    if [3,9,16,21,25,26,31,32].contains(index) {
                        let r = t*size.width
                        grain.addEllipse(in:CGRect(x:x-r,y:size.height-r,width:2*r,height:2*r))
                    } else if [4,8,12,14,17,22,23,27,30].contains(index) {
                        grain.move(to:CGPoint(x:t*size.width,y:0))
                        grain.addLine(to:CGPoint(x:t*size.width,y:size.height))
                    } else {
                        grain.move(to:CGPoint(x:0,y:t*size.height))
                        grain.addLine(to:CGPoint(x:size.width,y:t*size.height))
                    }
                }
                context.stroke(grain,with:.color(color),lineWidth:index == 21 ? 1.2:0.6)
                if index>=11 {
                    let center=CGPoint(x:x,y:size.height*(0.37+shift.height*0.22))
                    context.opacity=look.light*0.58
                    context.fill(layer,with:.radialGradient(Gradient(colors:[.white,color,.clear]),center:center,startRadius:0,endRadius:size.width*(index==20 ? 0.6:0.27)))
                    if [12,17,22,28].contains(index) {
                        var grid=Path()
                        for n in -18...50 {
                            for sign in [-1,1] {
                                let start=CGFloat(n)*size.width/30
                                grid.move(to:CGPoint(x:start,y:0));grid.addLine(to:CGPoint(x:start+CGFloat(sign)*size.height,y:size.height))
                            }
                        }
                        context.stroke(grid,with:.color(color.opacity(0.5)),lineWidth:index==17 ? 2:0.5)
                    }
                    if index==18 {context.stroke(layer,with:.color(color),lineWidth:9)}
                }
            }.allowsHitTesting(false)
        }
    }
}

struct IdentityStudio: View {
    @Binding var event:Event
    @State private var undo:[Identity] = []
    @State private var redo:[Identity] = []
    @State private var image:PhotosPickerItem?
    @State private var venue:PhotosPickerItem?
    @State private var title = ""
    @State private var error = ""
    @AppStorage("lookNames") private var saved = Data()
    @Environment(\.accessibilityReduceMotion) private var reduced
    private var library:[String:Identity] { (try? JSONDecoder().decode([String:Identity].self,from:saved)) ?? [:] }
    private func change(_ next:Identity) {
        guard event.appearance != next else {return}
        undo = Array((undo+[event.appearance]).suffix(60));redo=[];event.appearance=next
    }
    private var binding:Binding<Identity> { Binding(get:{event.appearance},set:{ next in change(next) }) }
    var body:some View {
        VStack(alignment:.leading,spacing:15) {
            HStack {
                Text("Direction artistique").font(.headline)
                Spacer()
                Button("Annuler",systemImage:"arrow.uturn.backward") {
                    if let previous = undo.popLast() { redo.append(event.appearance);event.appearance=previous }
                }.disabled(undo.isEmpty)
                Button("Rétablir",systemImage:"arrow.uturn.forward") {
                    if let next = redo.popLast() { undo.append(event.appearance);event.appearance=next }
                }.disabled(redo.isEmpty)
            }.labelStyle(.iconOnly)
            ScrollView(.horizontal,showsIndicators:false) {
                HStack {
                    ForEach(Identity.themes.indices,id:\.self) { i in
                        Button {
                            var next=event.appearance
                            next.theme=Identity.themes[i];next.accent=Identity.colors[i]
                            next.typeface=["Editorial","Botanical","Champagne"].contains(next.theme) ? "Éditoriale" : i == 9 ? "Technique" : "Arrondie"
                            change(next)
                        } label:{
                            VStack { Circle().fill(Color(ticketRGB:Identity.colors[i])).frame(width:28,height:28)
                                Text(Identity.themes[i]).font(.caption.bold())
                            }.padding(9).background(.white.opacity(event.appearance.theme == Identity.themes[i] ? 0.15 : 0.03),in:RoundedRectangle(cornerRadius:16))
                        }.buttonStyle(.plain)
                    }
                }
            }
            Picker("Typographie",selection:binding.typeface) {
                ForEach(["Arrondie","Classique","Éditoriale","Technique"],id:\.self) {Text($0)}
            }
            Picker("Boutons du site",selection:binding.button) {
                ForEach(["Capsule","Carré","Doux"],id:\.self) {Text($0)}
            }
            Picker("Matière du billet",selection:binding.material) {
                ForEach(Identity.finishes.filter{$0 != "Carbon"}+["Carbon"],id:\.self) {Text($0)}
            }
            HStack { Text("Lumière"); Slider(value:binding.light) }
            HStack { Text("Texture"); Slider(value:binding.texture) }
            HStack {
                PhotosPicker(selection:$image,matching:.images) { Label("Logo",systemImage:"photo.badge.plus") }
                if !event.appearance.logo.isEmpty {Button("Retirer") {binding.logo.wrappedValue=""}}
                TextField("Sticker ou texte",text:binding.sticker).onChange(of:event.appearance.sticker) {
                    event.appearance.sticker=String(event.appearance.sticker.prefix(12))
                }
            }
            Text("Glissez le texte et le logo sur le paysage. Ils apparaîtront sur le site public de l’événement.").font(.caption).foregroundStyle(.secondary)
            GeometryReader { geo in
                Landscape(event:event).overlay(BrandMark(identity:event.appearance))
                    .clipShape(RoundedRectangle(cornerRadius:16)).contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance:3).onChanged { drag in
                        var next = event.appearance
                        next.x = min(0.90,max(0.10,drag.location.x/max(1,geo.size.width)))
                        next.y = min(0.88,max(0.12,drag.location.y/max(1,geo.size.height)))
                        event.appearance=next
                    }.onEnded { drag in
                        var prev=event.appearance
                        prev.x=min(0.90,max(0.10,drag.startLocation.x/max(1,geo.size.width)))
                        prev.y=min(0.88,max(0.12,drag.startLocation.y/max(1,geo.size.height)))
                        undo.append(prev);redo=[]
                    })
            }.frame(height:145)
            Button("Créer une palette à partir de la couverture",systemImage:"eyedropper") {Task {await sample()}}
            if let tones=event.appearance.glaze, tones.count==2 {
                LinearGradient(colors:tones.map{Color(ticketRGB:$0)},startPoint:.leading,endPoint:.trailing).frame(height:30).clipShape(Capsule())
                ForEach(0..<2,id:\.self) { i in
                    ColorPicker(i==0 ? "Ombres":"Lumières",selection:Binding(get:{Color(ticketRGB:tones[i])},set:{ color in
                        var r:CGFloat=0,g:CGFloat=0,b:CGFloat=0,a:CGFloat=0
                        guard UIColor(color).getRed(&r,green:&g,blue:&b,alpha:&a) else{return}
                        var pair=event.appearance.glaze ?? tones
                        pair[i]=[r,g,b].map{String(format:"%02x",Int(max(0,min(1,$0))*255))}.joined()
                        binding.glaze.wrappedValue=pair
                    }),supportsOpacity:false)
                }
                Button("Retirer le dégradé"){binding.glaze.wrappedValue=nil}
            }
            TextField("Signature du billet",text:binding.signature).onChange(of:event.appearance.signature) {
                event.appearance.signature=String(event.appearance.signature.prefix(24))
            }
            Toggle("Utiliser les badges comme catégories d’accès",isOn:binding.categories)
            Text("Le badge devient visible sur le billet personnel. N’y inscrivez aucune note privée.").font(.caption).foregroundStyle(.secondary)
            PhotosPicker(selection:$venue,matching:.images) { Label("Photo publique du lieu",systemImage:"mappin") }
            if !event.appearance.location.isEmpty { Button("Retirer la photo du lieu") { binding.location.wrappedValue="" } }
            TextField("Musique · URL HTTPS d’un fichier audio",text:binding.music).textInputAutocapitalization(.never).keyboardType(.URL)
            HStack {
                TextField("Nom du thème",text:$title)
                Button("Garder") {
                    var all=library;var copy=event.appearance
                    copy.location="";copy.music="";copy.categories=false
                    copy.pulse?.dress="";copy.pulse?.video="";copy.pulse?.zones="";copy.pulse?.thanks=""
                    all[title.clean]=copy;saved=(try? JSONEncoder().encode(all)) ?? saved;title=""
                }.disabled(title.clean.isEmpty || library.count >= 12)
            }
            if !library.isEmpty {
                Menu("Mes thèmes sur cet iPhone") {
                    ForEach(library.keys.sorted(),id:\.self) { name in
                        Button(name) { if var next=library[name] {
                            next.location=event.appearance.location;next.music=event.appearance.music;next.categories=event.appearance.categories;change(next)
                        } }
                        Button("Retirer "+name,role:.destructive) { var all=library;all[name]=nil;saved=(try? JSONEncoder().encode(all)) ?? saved }
                    }
                }
            }
            if !error.isEmpty { Text(error).font(.caption).foregroundStyle(.orange) }
            Text("Aperçu coordonné").font(.headline)
            EventHero(event:event,compact:true,preview:true)
            HStack {
                ForEach(["Invitation","Site"],id:\.self) { label in
                    VStack(alignment:.leading) {
                        Text(label).font(.caption.bold()).foregroundStyle(event.identityColor)
                        Landscape(event:event,live:false).overlay(BrandMark(identity:event.appearance)).frame(height:64).clipShape(RoundedRectangle(cornerRadius:9))
                        Text(event.name).font(.system(.headline,design:event.appearance.design)).lineLimit(1)
                        Text(label == "Site" ? "Répondre" : event.venue).font(.caption).padding(6).background(event.identityColor.opacity(0.17),in:RoundedRectangle(cornerRadius:event.appearance.button == "Carré" ? 3 : 16))
                    }.frame(maxWidth:.infinity,alignment:.leading)
                }
            }
            AdmissionPass(event:event,name:"Camille Martin",seats:1,token:nil,still:true)
        }.textFieldStyle(.roundedBorder).padding().panel()
         .animation(reduced ? nil : .easeInOut(duration:0.28),value:event.appearance.theme)
         .task(id:image) { if let image {await photo(image,logo:true)} }
         .task(id:venue) { if let venue {await photo(venue,logo:false)} }
    }
    private func photo(_ item:PhotosPickerItem,logo:Bool) async {
        guard let data=try? await item.loadTransferable(type:Data.self),let source=UIImage(data:data),
              let small=await source.byPreparingThumbnail(ofSize:CGSize(width:logo ? 144 : 640,height:logo ? 144 : 420)),
              let encoded=small.jpegData(compressionQuality:0.62)?.base64EncodedString(),encoded.count < (logo ? 32000 : 150000) else {
            error="Photo trop lourde ou illisible.";return
        }
        guard !Task.isCancelled else{return}
        if logo {binding.logo.wrappedValue=encoded} else {binding.location.wrappedValue=encoded};error=""
    }
    private func sample() async {
        let index=event.art,photo=event.cover
        guard let image=await Artwork.shared.image(index,photo:photo)?.cgImage else {error="Choisissez d’abord une illustration ou une photo.";return}
        guard index==event.art,photo==event.cover else{return}
        let input=CIImage(cgImage:image)
        let avg=input.applyingFilter("CIAreaAverage",parameters:["inputExtent":CIVector(cgRect:input.extent)])
        var rgba=[UInt8](repeating:0,count:4)
        CIContext().render(avg,toBitmap:&rgba,rowBytes:4,bounds:CGRect(x:0,y:0,width:1,height:1),format:.RGBA8,colorSpace:CGColorSpaceCreateDeviceRGB())
        var next=event.appearance
        next.accent=rgba.prefix(3).map{String(format:"%02x",Int($0)/2+127)}.joined()
        let context=CIContext()
        next.glaze=[0.0,0.5].map{ x in
            var rect=input.extent
            rect.origin.x += x*rect.width
            rect.size.width /= 2
            let part=input.applyingFilter("CIAreaAverage",parameters:["inputExtent":CIVector(cgRect:rect)])
            context.render(part,toBitmap:&rgba,rowBytes:4,bounds:CGRect(x:0,y:0,width:1,height:1),format:.RGBA8,colorSpace:CGColorSpaceCreateDeviceRGB())
            return rgba.prefix(3).map{String(format:"%02x",Int($0))}.joined()
        }
        change(next);error=""
    }
}
