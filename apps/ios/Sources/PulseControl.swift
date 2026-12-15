import SwiftUI
import CryptoKit
import AVFoundation
import VisionKit

struct PulseControl:View {
    @Environment(Desk.self) var desk
    @Environment(\.scenePhase) var phase
    @Environment(\.dismiss) private var dismiss
    let event:Event
    @State private var reports:[UUID:PulseReport]=[:]
    @AppStorage("pulseWatch") var watch=false
    var body:some View {
        List {
            Section(event.name) {
                NavigationLink {Radio(event:event)} label:{Label("Radio de l’équipe",systemImage:"waveform")}
                if !desk.demo {
                    NavigationLink {DisplayLink(event:event,widget:false)} label:{Label("Eventy TV",systemImage:"tv")}
                    NavigationLink {DisplayLink(event:event,widget:true)} label:{Label("Widget d’accueil",systemImage:"rectangle.grid.1x2")}
                    Toggle("Partager les compteurs avec ma Watch",isOn:$watch)
                        .onChange(of:watch){_,enabled in if !enabled {Wrist.shared.clear()} else {Task{await desk.sendToWatch()}}}
                }
            }
            Section("Eventy Live · événements ouverts") {
                ForEach(desk.data.events.filter{$0.canScan}){item in
                    Button {desk.activeID=item.id;dismiss()} label:{
                        VStack(alignment:.leading,spacing:9) {
                            Text(item.name).font(.headline)
                            if let r=reports[item.id] {
                                HStack{
                                    Label("\(r.inside) sur place",systemImage:"person.2")
                                    Spacer()
                                    Label("\(r.open)",systemImage:"exclamationmark.triangle").foregroundStyle(r.open==0 ? Color.mint:.orange)
                                }.font(.subheadline.monospacedDigit())
                                ProgressView(value:Double(r.inside),total:Double(max(1,r.inside,item.capacity ?? r.expected))).tint(.mint)
                            } else {Text("En attente de données").font(.caption)}
                        }.padding(.vertical,7)
                    }.buttonStyle(.plain)
                }
            }
        }.navigationTitle("Pulse").task(id:phase){
            guard phase == .active else{return}
            while !Task.isCancelled {
                for item in desk.data.events where item.canScan {
                    if Task.isCancelled {return}
                    reports[item.id]=try? await desk.report(item.id)
                }
                try? await Task.sleep(for:.seconds(15))
            }
        }
    }
}
private struct LinkStatus:Decodable {
    var until:Date?
    var mode:String?
}
private struct DisplayLink:View {
    @AppStorage("portal") private var tvHost=Supabase.portalURL
    let event:Event
    let widget:Bool
    @Environment(Desk.self) var desk
    @Environment(\.scenePhase) var phase
    @State private var scanning=false
    @State private var link=LinkStatus()
    @State private var message=""
    @State private var key=""
    @State private var code=""
    @State private var busy=false
    var body:some View {
        Form {
            Section(event.name){
                if let until=link.until {
                    Label("Associé jusqu’au "+until.eventyTime,systemImage:"checkmark.circle.fill").foregroundStyle(.mint)
                    if !widget {
                        ForEach(["mix","count","photo","news","poll","pause"],id:\.self){mode in
                            Button {Task{await send("mode",mode:mode)}} label:{
                                Label(["mix":"Diaporama","count":"Présences","photo":"Album","news":"Annonces","poll":"Votes","pause":"Pause"][mode] ?? mode,systemImage:link.mode==mode ? "checkmark.circle.fill":"circle")
                            }
                        }
                    }
                    Button("Déconnecter",role:.destructive){Task{await send("stop")}}
                }
                if !message.isEmpty {Text(message).foregroundStyle(.orange)}
            }
            if widget {
                Section("Widget · 12 heures") {
                    Text("Ajoutez le widget Pulse sur l’écran d’accueil. Maintenez-le appuyé, choisissez Modifier le widget, puis collez le code privé. Il affiche seulement les présences et les alertes, au rythme choisi par iOS.")
                    Button("Générer un code privé"){
                        let token=(UUID().uuidString+UUID().uuidString).replacingOccurrences(of:"-",with:"").lowercased()
                        let hash=SHA256.hash(data:Data(token.utf8)).map{String(format:"%02x",$0)}.joined()
                        Task {await send("pair",hash:hash,token:token)}
                    }
                    if !key.isEmpty {
                        Button("Copier le code pour 2 minutes"){
                            UIPasteboard.general.setItems([["public.utf8-plain-text":key]],options:[.localOnly:true,.expirationDate:Date.now.addingTimeInterval(120)])
                            message="Code copié sur cet iPhone."
                        }
                    }
                }
            } else {
                Section("Association · 12 heures") {
                    Text("Ouvrez "+tvHost+"/tv sur l’écran de votre choix. Vérifiez le lieu avant de confirmer. Les photos approuvées, annonces, votes et effectifs pourront y apparaître.")
                    if scanning && phase == .active {
                        Camera(read:read,failed:{scanning=false;message="Caméra indisponible."}).aspectRatio(1,contentMode:.fit)
                        Button("Annuler"){scanning=false}
                    } else if !code.isEmpty {
                        Button("Associer cet écran à "+event.name){let hash=code;code="";Task{await send("pair",hash:hash)}}
                        Button("Annuler"){code=""}
                    } else {
                        Button("Scanner le QR de la TV"){
                            Task{
                                if await AVCaptureDevice.requestAccess(for:.video),DataScannerViewController.isSupported,DataScannerViewController.isAvailable {scanning=true}
                                else {message="Autorisez la caméra sur un appareil compatible."}
                            }
                        }
                    }
                }
            }
        }.disabled(busy).navigationTitle(widget ? "Widget":"Eventy TV")
        .task{await send("status")}
    }
    func read(_ value:String) {
        guard scanning,value.range(of:"^eventy-tv:[0-9a-f]{64}$",options:.regularExpression) != nil else{return}
        scanning=false;code=String(value.suffix(64))
    }
    func send(_ op:String,mode:String="",hash:String="",token:String="") async {
        guard let client=desk.source as? Supabase,!busy else{return}
        busy=true;defer{busy=false}
        do {
            link=try await client.control(event.id,["op":op,"kind":widget ? "widget":"tv","hash":hash,"mode":mode])
            message=""
            if op=="pair" || op=="stop" {key=token}
        }catch{message="Action non confirmée. Réessayez."}
    }
}
