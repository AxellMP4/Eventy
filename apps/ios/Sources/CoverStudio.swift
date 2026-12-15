import SwiftUI
import PhotosUI

// Le catalogue local ne transite jamais dans l'instantané Supabase.
@MainActor private enum Artwork {
    static let atlas = UIImage(named:"Landscapes.jpg")?.cgImage
    static let cache = NSCache<NSString,UIImage>()
    static func image(_ index: Int, photo: String = "") -> UIImage? {
        let key = (photo.isEmpty ? "scene-\(index)" : photo) as NSString
        if let cached = cache.object(forKey:key) { return cached }
        let result: UIImage
        if !photo.isEmpty, let data = Data(base64Encoded:photo), let custom = UIImage(data:data) {
            result = custom
        } else if Scenery.names.indices.contains(index),
                  let crop = atlas?.cropping(to:CGRect(x:index%6*1000,y:index/6*420,width:1000,height:420)) {
            result = UIImage(cgImage:crop)
        } else { return nil }
        cache.countLimit = 44
        cache.setObject(result,forKey:key)
        return result
    }
}

struct Landscape: View {
    let event: Event
    var live = true
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.scenePhase) private var phase

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                if let image = Artwork.image(event.art, photo:event.cover) {
                    Image(uiImage:image).resizable().scaledToFill()
                        .frame(width:proxy.size.width,height:proxy.size.height,alignment:event.cover.isEmpty ? .trailing : .center)
                        .clipped()
                } else { Horizon(daylight:!event.published) }
                if live && !reduced && phase == .active && event.motion > 0 {
                    SkyMotion(effect:event.motion).id(event.motion)
                }
            }
            .hueRotation(.degrees(Double(event.hue)))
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
    private let families = ["Reliefs","Rivages","Villes","Cosmos","Terres","Poésie"]
    private let effects = ["Fixe","Halo","Lucioles","Neige"]
    var body: some View {
        VStack(spacing:0) {
            EventHero(event:event,compact:true,preview:true)
                .animation(reduced ? nil : .easeInOut(duration:0.35),value:event.art)
                .padding(.horizontal,16).padding(.bottom,10)
            ScrollView {
                VStack(alignment:.leading,spacing:16) {
                    HStack {
                        Text("Collection").font(.headline)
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
                                            family = i
                                            reader.scrollTo(i,anchor:.center)
                                        }
                                    }.font(.subheadline.bold()).padding(.horizontal,14).frame(minHeight:42)
                                        .foregroundStyle(i == family ? Color.black : Color.white)
                                        .background(i == family ? Color.ice : Color.surface,in:Capsule())
                                        .accessibilityAddTraits(i == family ? .isSelected : []).id(i)
                                }
                            }
                        }.scrollIndicators(.hidden)
                            .onAppear { family = max(0,event.art/6); reader.scrollTo(family,anchor:.center) }
                    }
                    LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:12),count:type.isAccessibilitySize ? 1 : 2),spacing:14) {
                        ForEach((family*6)..<(family*6+6),id:\.self) { index in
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
                if let image = Artwork.image(index) {
                    Image(uiImage:image).resizable().aspectRatio(1000/420,contentMode:.fit)
                        .clipShape(RoundedRectangle(cornerRadius:13))
                        .overlay { RoundedRectangle(cornerRadius:13).strokeBorder(selected ? Color.ice : .white.opacity(0.16),lineWidth:selected ? 2 : 1) }
                        .overlay(alignment:.topTrailing) {
                            if selected { Image(systemName:"checkmark.circle.fill").foregroundStyle(.black,Color.ice).padding(6) }
                        }
                }
                Text(Scenery.names[index]).font(.caption.bold()).foregroundStyle(selected ? Color.ice : .white)
            }
        }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
    }
}
