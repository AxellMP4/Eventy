import SwiftUI
import CryptoKit
import AVFoundation
import VisionKit

extension Supabase {
    func control<T:Decodable>(_ id:UUID,_ args:[String:Any]) async throws ->T {
        let data=try await rpc("control",["p_event":id.uuidString,"p_data":args])
        let decoder=JSONDecoder()
        decoder.dateDecodingStrategy = .custom { dec in
            let raw=try dec.singleValueContainer().decode(String.self)
            let f=ISO8601DateFormatter()
            f.formatOptions=[.withInternetDateTime,.withFractionalSeconds]
            if let date=f.date(from:raw){return date}
            f.formatOptions=[.withInternetDateTime]
            if let date=f.date(from:raw){return date}
            throw Failure("Date indisponible")
        }
        return try decoder.decode(T.self,from:data)
    }
}
private struct Line:Identifiable,Decodable {
    let id:UUID,agent:String,body:String,sent:Date,voice:Bool
}
private struct Clip:Decodable {let audio:String}
struct Radio:View {
    @Environment(Desk.self) var desk
    @Environment(\.scenePhase) var phase
    let event:Event
    @State private var lines:[Line]=[]
    @State private var bodyText=""
    @State private var error=""
    @State private var sending=false
    @State private var recorder:AVAudioRecorder?
    @State private var player:AVAudioPlayer?
    @State private var audio=""
    @State private var arming=false
    @State private var timeout:Task<Void,Never>?
    @State private var generation=UUID()
    var body:some View {
        List {
            Section {
                ScrollView(.horizontal,showsIndicators:false){
                    HStack {ForEach(["Renfort à l’entrée","Tout est prêt","Pause demandée","Bien reçu"],id:\.self){s in
                        Button(s){bodyText=s}.buttonStyle(.bordered)
                    }}
                }
                TextField("Message à l’équipe",text:$bodyText,axis:.vertical)
                if recorder != nil {Button("Terminer l’enregistrement"){finish()}.tint(.orange)}
                else if audio.isEmpty {
                    Button("Enregistrer · 12 s max",systemImage:"mic.fill"){Task{await record()}}.disabled(arming || desk.demo)
                } else {
                    Button("Écouter le brouillon"){play(audio)}
                    Button("Effacer le vocal",role:.destructive){audio="";player?.stop()}
                }
                Button("Envoyer à l’équipe",systemImage:"paperplane.fill"){Task{await post()}}
                    .disabled(sending || arming || recorder != nil || (bodyText.clean.isEmpty && audio.isEmpty) || bodyText.count>200)
                if !error.isEmpty {Text(error).foregroundStyle(.orange)}
            } footer:{Text("Canal privé de cet événement. Les 40 derniers messages sont consultables pendant 12 h. Évitez les informations personnelles.")}
            ForEach(lines){line in
                VStack(alignment:.leading,spacing:6){
                    HStack{Text("Agent "+line.agent);Spacer();Text(line.sent,style:.time)}.font(.caption).foregroundStyle(.secondary)
                    Text(line.body)
                    if line.voice {Button("Écouter",systemImage:"play.circle"){Task{await listen(line)}}}
                }
            }
        }.navigationTitle("Radio · "+event.name).navigationBarTitleDisplayMode(.inline)
        .task(id:phase){
            guard phase == .active,!desk.demo,let client=desk.source as? Supabase else{return}
            while !Task.isCancelled {
                let key=generation
                do{
                    let data:[Line]=try await client.control(event.id,["op":"read"])
                    if !Task.isCancelled && key==generation {lines=data}
                }catch{if !Task.isCancelled {self.error="Canal indisponible"}}
                try? await Task.sleep(for:.seconds(6))
            }
        }
        .onChange(of:phase){if phase == .background {stop()}}
        .onDisappear{stop()}
    }
    func stop(){generation=UUID();finish(discard:true);player?.stop();try? AVAudioSession.sharedInstance().setActive(false,options:.notifyOthersOnDeactivation)}
    func post() async {
        guard !sending else{return}
        sending=true;defer{sending=false}
        let text=bodyText.clean.isEmpty ? "Message vocal":bodyText.clean
        do {
            generation=UUID()
            if let client=desk.source as? Supabase {
                lines=try await client.control(event.id,["op":"talk","body":text,"audio":audio])
            } else {lines.insert(Line(id:UUID(),agent:"Démo",body:text,sent:.now,voice:false),at:0)}
            generation=UUID();bodyText="";audio="";error=""
        }catch{self.error="Envoi non confirmé. Consultez le canal."}
    }
    private func listen(_ line:Line) async {
        guard let client=desk.source as? Supabase else{return}
        let key=generation
        do{
            let clip:Clip=try await client.control(event.id,["op":"play","id":line.id.uuidString])
            if generation==key && phase == .active {play(clip.audio)}
        }catch{self.error="Vocal indisponible."}
    }
    func play(_ value:String){
        guard let data=Data(base64Encoded:value),recorder==nil else{return}
        player=try? AVAudioPlayer(data:data)
        if player?.play() != true {error="Lecture impossible."}
    }
    func record() async {
        arming=true;defer{arming=false}
        let key=generation
        guard await AVAudioApplication.requestRecordPermission(),generation==key,phase == .active else{error="Autorisez le microphone avant d’enregistrer.";return}
        let url=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString+".m4a")
        do{
            player?.stop()
            let session=AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord,mode:.default,options:[.defaultToSpeaker])
            try session.setActive(true)
            let rec=try AVAudioRecorder(url:url,settings:[AVFormatIDKey:kAudioFormatMPEG4AAC,AVSampleRateKey:22050,AVNumberOfChannelsKey:1,AVEncoderBitRateKey:32000])
            guard rec.record(forDuration:12) else{throw Failure("Micro indisponible")}
            recorder=rec
            timeout=Task{try? await Task.sleep(for:.seconds(12));if !Task.isCancelled {finish()}}
        }catch{try? FileManager.default.removeItem(at:url);self.error="Micro indisponible."}
    }
    func finish(discard:Bool=false){
        timeout?.cancel()
        guard let rec=recorder else{return}
        rec.stop();recorder=nil
        defer{try? FileManager.default.removeItem(at:rec.url);try? AVAudioSession.sharedInstance().setActive(false,options:.notifyOthersOnDeactivation)}
        if !discard,let data=try? Data(contentsOf:rec.url),data.count<=67500 {audio=data.base64EncodedString()}
        else if !discard {error="Vocal trop volumineux."}
    }
}
