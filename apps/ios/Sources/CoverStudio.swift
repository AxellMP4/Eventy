import SwiftUI
import PhotosUI

// Une seule planche en mémoire. Chaque vignette possède ses pixels et ne retient
// pas toute la planche JPEG après un changement de famille.
actor Artwork {
    static let shared = Artwork()
    private let tiles = NSCache<NSString,UIImage>()
    private let sheets = NSCache<NSNumber,UIImage>()

    private init() {
        tiles.totalCostLimit = 36 * 1024 * 1024
        tiles.countLimit = 32
        sheets.countLimit = 1
    }

    private func atlas(_ n:Int) -> CGImage? {
        let key = NSNumber(value:n)
        if let source=sheets.object(forKey:key) {return source.cgImage}
        sheets.removeAllObjects()
        guard let file=Bundle.main.url(forResource:"Landscapes"+(n==0 ? "":String(n)),withExtension:"jpg"),
              let image=UIImage(contentsOfFile:file.path) else{return nil}
        sheets.setObject(image,forKey:key)
        return image.cgImage
    }

    func image(_ index:Int,photo:String="") -> UIImage? {
        guard !Task.isCancelled else {return nil}
        let key = (photo.isEmpty ? "scene-\(index)" : photo) as NSString
        if let cached=tiles.object(forKey:key) {return cached}
        let image: UIImage
        if !photo.isEmpty,let data=Data(base64Encoded:photo),let original=UIImage(data:data) {
            image=original.preparingForDisplay() ?? original
        } else {
            guard Scenery.names.indices.contains(index),
                  let crop=atlas(index/36)?.cropping(to:CGRect(x:index%6*1000,y:index%36/6*420,width:1000,height:420)),
                  let context=CGContext(data:nil,width:1000,height:420,bitsPerComponent:8,bytesPerRow:0,
                    space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue)
            else {return nil}
            context.draw(crop,in:CGRect(x:0,y:0,width:1000,height:420))
            guard let copy=context.makeImage() else{return nil}
            image=UIImage(cgImage:copy)
        }
        let cost=image.cgImage.map{$0.bytesPerRow * $0.height} ?? 0
        tiles.setObject(image,forKey:key,cost:cost)
        return image
    }
}

private struct CoverSource: Equatable {
    let index:Int
    let photo:String
}

private struct CoverImage:View {
    let index:Int
    var photo=""
    @State private var displayed:CoverSource?
    @State private var image:UIImage?

    var body:some View {
        let source=CoverSource(index:index,photo:photo)
        GeometryReader { geo in
            if source==displayed,let image {
                Image(uiImage:image).resizable().scaledToFill()
                    .frame(width:geo.size.width,height:geo.size.height,alignment:photo.isEmpty ? .trailing:.center)
                    .clipped()
            } else {
                Color.black.opacity(0.25)
            }
        }
        .task(id:source) {
            guard displayed != source || image == nil else{return}
            let next=await Artwork.shared.image(index,photo:photo)
            guard !Task.isCancelled else{return}
            image=next
            displayed=source
        }
    }
}

struct Landscape: View {
    @AppStorage("echoMotion") private var motion=1
    let event: Event
    var live = true
    var localSky = false
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.scenePhase) private var phase

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                if !event.cover.isEmpty || Scenery.names.indices.contains(event.art) {
                    CoverImage(index:event.art,photo:event.cover)
                } else if localSky {
                    TimelineView(.periodic(from:.now,by:300)) { context in
                        let calendar = Calendar.current
                        let hours = Double(calendar.component(.hour,from:context.date))+Double(calendar.component(.minute,from:context.date))/60
                        let daylight = hours >= 6 && hours < 20
                        let t = daylight ? (hours-6)/14 : (hours<6 ? hours+4 : hours-20)/10
                        Horizon(daylight:daylight,progress:t)
                    }
                } else { Horizon(daylight:!event.published) }
                if live && !reduced && motion>0 && !EchoMotion.constrained && phase == .active && event.motion > 0 {
                    SkyMotion(effect:event.motion).id(event.motion)
                    if motion==2 && event.art>=150 && event.cover.isEmpty {
                        EclipseDust(variant:(event.art-150)/6%3).allowsHitTesting(false)
                    }
                }
            }
            .hueRotation(.degrees(Double(event.hue)))
            .overlay {
                if let tones=event.appearance.glaze, tones.count==2 {
                    LinearGradient(colors:tones.map{Color(ticketRGB:$0)},startPoint:.bottomLeading,endPoint:.topTrailing).opacity(0.42)
                }
            }
            .overlay{if live && localSky {EclipseLight(event:event)}}
            .overlay {
                LinearGradient(stops:[.init(color:.black.opacity(0.82),location:0),
                                      .init(color:.black.opacity(0.48),location:0.46),
                                      .init(color:.black.opacity(0.02),location:0.86)],
                               startPoint:.leading,endPoint:.trailing)
            }
            .overlay { LinearGradient(colors:[.clear,.black.opacity(0.55)],startPoint:.center,endPoint:.bottom) }
            .clipped()
        }.accessibilityHidden(true).allowsHitTesting(false)
    }
}

private struct SkyMotion: View {
    let effect: Int
    @State private var flow = false
    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width, h = proxy.size.height
            if effect == 1 {
                RadialGradient(colors:[.white.opacity(0.36),.clear],center:.center,startRadius:0,endRadius:h*0.68)
                    .frame(width:h*1.6,height:h*1.6)
                    .scaleEffect(flow ? 1.15 : 0.63)
                    .opacity(flow ? 1 : 0.28)
                    .position(x:w*0.79,y:h*0.36)
                    .animation(.easeInOut(duration:3.8).repeatForever(),value:flow)
            } else {
                ForEach(0..<14,id:\.self) { i in
                    let size = CGFloat(2+i%4)
                    Circle().fill(.white).frame(width:size,height:size)
                        .opacity(flow ? 0.06 : 0.86)
                        .offset(x:flow ? 16 : -6, y:flow ? (effect == 2 ? -h*0.32 : h*0.38) : 0)
                        .position(x:w*CGFloat((i*37+11)%100)/100, y:h*CGFloat((i*19+5)%75+10)/100)
                        .animation(.easeInOut(duration:Double(3+i%4)).repeatForever().delay(Double(i)*0.22),value:flow)
                }
            }
        }.onAppear { flow = true }
    }
}

struct CoverStudio: View {
    @Binding var event: Event
    @State private var family = 0
    @State private var photo: PhotosPickerItem?
    @State private var loading = false
    @State private var problem: String?
    @AppStorage("haptics") private var haptics = true
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.dynamicTypeSize) private var type
    private let families = ["Reliefs","Rivages","Villes","Cosmos","Terres","Poésie","Fêtes","Grand large","Escales","Jardins","Lumières","Songes","Fjords","Médinas","Balnéaire","Pinèdes","Orbite","Sommets","Club","Saisons","Gratte-ciel","Marées","Rosaces","Montgolfières","Rubans","Tokyo Midnight","Riviera","Paris Lumière","Éclipse","Sakura","Grand Hôtel","Cosmos","Ibiza","Neige éternelle","Liquid Metal","Champagne","Aurora","Kyoto","Amalfi","Londres","Lune de sang","Magnolia","Opéra","Andromède","Palm Springs","Dolomites","Ondes","Rosé","Grand Nord","Feux de Seine"]
    @AppStorage("likedCovers") private var liked = ""
    @State private var favoritesOnly = false
    private var favorites: [Int] { liked.split(separator:",").compactMap { Int($0) }.filter { Scenery.names.indices.contains($0) } }
    private var artworkIDs: [Int] { favoritesOnly ? favorites : Array((family*6)..<(family*6+6)) }
    private func favorite(_ index:Int) {
        var ids = favorites
        if ids.contains(index) { ids.removeAll { $0 == index } }
        else { ids.insert(index,at:0) }
        liked = ids.map { String($0) }.joined(separator:",")
    }
    private let effects = ["Fixe","Halo","Lucioles","Neige"]
    var body: some View {
        VStack(spacing:0) {
            if !type.isAccessibilitySize {
                EventHero(event:event,compact:true,preview:true)
                .animation(reduced ? nil : .easeInOut(duration:0.35),value:event.art)
                .padding(.horizontal,16).padding(.bottom,10)
            }
            ScrollView {
                VStack(alignment:.leading,spacing:16) {
                    if type.isAccessibilitySize { EventHero(event:event,compact:true,preview:true) }
                    HStack {
                        Button { favoritesOnly.toggle() } label: {
                            Label("Favoris",systemImage:favoritesOnly ? "heart.fill" : "heart")
                        }.font(.subheadline.bold()).tint(favoritesOnly ? .pink : .ice)
                        Spacer()
                        PhotosPicker(selection:$photo,matching:.images) {
                            Label("Mes photos",systemImage:"photo.on.rectangle")
                        }.font(.subheadline.bold()).frame(minHeight:44)
                    }
                    if loading { ProgressView("Préparation de la photo…") }
                    if let problem { Text(problem).foregroundStyle(.orange) }
                    ScrollViewReader { reader in
                        ScrollView(.horizontal) {
                            HStack {
                                ForEach(families.indices,id:\.self) { i in
                                    Button(families[i]) {
                                        withAnimation(reduced ? nil : .snappy) {
                                            favoritesOnly = false; family = i
                                            reader.scrollTo(i,anchor:.center)
                                        }
                                    }.font(.subheadline.bold()).padding(.horizontal,14).frame(minHeight:42)
                                        .foregroundStyle(!favoritesOnly && i == family ? Color.black : Color.white)
                                        .background(!favoritesOnly && i == family ? Color.ice : Color.surface,in:Capsule())
                                        .accessibilityAddTraits(!favoritesOnly && i == family ? .isSelected : []).id(i)
                                }
                            }
                        }.scrollIndicators(.hidden)
                            .onAppear { family = max(0,event.art/6); reader.scrollTo(family,anchor:.center) }
                    }
                    if favoritesOnly && favorites.isEmpty {
                        ContentUnavailableView("Aucun favori",systemImage:"heart",description:Text("Touchez le cœur d’une illustration pour la retrouver ici."))
                    }
                    LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:12),count:type.isAccessibilitySize ? 1 : 2),spacing:14) {
                        ForEach(artworkIDs,id:\.self) { index in
                            thumbnail(index)
                        }
                    }
                    VStack(alignment:.leading,spacing:12) {
                        Text("Animation").font(.headline)
                        Picker("Animation",selection:$event.motion) {
                            ForEach(effects.indices,id:\.self) { i in Text(effects[i]).tag(i) }
                        }.pickerStyle(.segmented)
                        if reduced { Text("Les animations sont masquées sur cet appareil.").font(.caption) }
                        HStack {
                            Text("Teinte").font(.headline)
                            Spacer()
                            Button("Réinitialiser") { event.hue = 0 }.font(.caption.bold()).disabled(event.hue == 0)
                        }
                        Slider(value:Binding(get:{ Double(event.hue) },set:{ event.hue = Int($0) }),in:-180...180,step:1)
                            .accessibilityLabel("Teinte").accessibilityValue("\(event.hue) degrés")
                    }.padding(16).panel()
                    Button("Rétablir le paysage d’origine") {
                        event.art = -1; event.cover = ""; event.hue = 0; event.motion = 0; photo = nil
                    }
                    Text("Toute personne ayant le lien verra cette couverture après publication. Revenez à l’événement pour enregistrer.").font(.footnote).foregroundStyle(.secondary)
                }.padding(.horizontal,16).padding(.bottom,36)
            }
        }.eventyPage("Couverture")
        .sensoryFeedback(.selection,trigger:event.art) { _,_ in haptics }
        .sensoryFeedback(.selection,trigger:event.motion) { _,_ in haptics }
        .task(id:photo) {
            guard let photo else { loading = false; return }
            loading = true; problem = nil
            defer { if self.photo == photo { loading = false } }
            do {
                guard let data = try await photo.loadTransferable(type:Data.self),let image = UIImage(data:data),
                      let thumb = await image.byPreparingThumbnail(ofSize:CGSize(width:960,height:960))
                else { throw Failure("Image illisible.") }
                try Task.checkCancellation()
                for quality in [0.8,0.6,0.42,0.28] {
                    if let jpeg = thumb.jpegData(compressionQuality:quality),jpeg.count <= 120000 {
                        event.art = -1; event.cover = jpeg.base64EncodedString(); event.hue = 0
                        return
                    }
                }
                problem = "La photo est trop détaillée. Essayez une autre image."
            } catch { if !Task.isCancelled { problem = "Photo indisponible. Réessayez." } }
        }
    }

    private func thumbnail(_ index:Int) -> some View {
        let selected = event.art == index && event.cover.isEmpty
        return Button {
            photo = nil; problem = nil
            withAnimation(reduced ? nil : .snappy) { event.cover = ""; event.art = index }
        } label: {
            VStack(alignment:.leading,spacing:5) {
                CoverImage(index:index).aspectRatio(1000/420,contentMode:.fit)
                        .clipShape(RoundedRectangle(cornerRadius:13))
                        .overlay { RoundedRectangle(cornerRadius:13).strokeBorder(selected ? Color.ice : .white.opacity(0.16),lineWidth:selected ? 2 : 1) }
                        .overlay(alignment:.topTrailing) {
                            if selected { Image(systemName:"checkmark.circle.fill").foregroundStyle(.black,Color.ice).padding(6) }
                        }
                Text(Scenery.names[index]).font(.caption.bold()).foregroundStyle(selected ? Color.ice : .white)
            }
        }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
        .overlay(alignment:.topLeading) {
            Button { favorite(index) } label: {
                Image(systemName:favorites.contains(index) ? "heart.fill" : "heart")
                    .font(.caption.bold()).foregroundStyle(favorites.contains(index) ? .pink : .white)
                    .frame(width:26,height:26).background(.black.opacity(0.58),in:Circle()).frame(width:44,height:44)
            }.accessibilityLabel((favorites.contains(index) ? "Retirer des favoris " : "Ajouter aux favoris ") + Scenery.names[index])
        }
    }
}

private struct EclipseDust:View {
    let variant:Int
    var body:some View {
        TimelineView(.animation(minimumInterval:1.0/24)){ tick in
            Canvas{ctx,size in
                let time=tick.date.timeIntervalSinceReferenceDate
                for n in 0..<18 {
                    let i=Double(n)
                    let f=(time/(9+i.truncatingRemainder(dividingBy:5))+i*0.618).truncatingRemainder(dividingBy:1)
                    let x=size.width*((i*0.382).truncatingRemainder(dividingBy:1)+0.05*sin(f*6.28+i))
                    let y=size.height*(variant==1 ? f:1-f)
                    let r=1.5+1.5*sin(f*3.14)
                    let rect=CGRect(x:x,y:y,width:variant==2 ? r*3:r,height:variant==1 ? r*2:r)
                    ctx.fill(Path(ellipseIn:rect),with:.color(.white.opacity(0.52*sin(f*3.14))))
                }
            }
        }
    }
}
