import SwiftUI

struct Memories:View {
    let event:Event
    let plan:Planning
    @State private var document:URL?
    @State private var error=""
    @State private var excluded:Set<UUID>=[]
    private var pages:[Post] {
        plan.data.posts.filter{$0.visible && ["note","photo"].contains($0.kind)}
    }
    private var selected:[Post] {pages.filter{!excluded.contains($0.id)}}
    var body:some View {
        List {
            Section {
                EventHero(event:event,compact:true)
                Text("Une présentation animée à ouvrir dans un navigateur. Les cartes contiennent le nom de l’événement, la date, le nombre de photos et les souvenirs sélectionnés. Aucun QR ni lien de billet.").font(.footnote).foregroundStyle(.secondary)
                if let document {
                    ShareLink(item:document) {Label("Partager la présentation",systemImage:"square.and.arrow.up")}
                } else {
                    Button("Créer la présentation",systemImage:"wand.and.stars") {generate()}
                        .disabled(!plan.message.isEmpty || plan.busy)
                }
                if !error.isEmpty { Text(error) }
            }
            Section("Publications approuvées · \(selected.count)") {
                ForEach(pages) { post in
                    Button {
                        if !excluded.insert(post.id).inserted {excluded.remove(post.id)}
                        discard()
                    } label:{
                        HStack {
                            if let image=post.image {Image(uiImage:image).resizable().scaledToFill().frame(width:68,height:68).clipShape(RoundedRectangle(cornerRadius:12))}
                            Text(post.body).foregroundStyle(.white)
                            Spacer()
                            Image(systemName:excluded.contains(post.id) ? "circle" : "checkmark.circle.fill")
                        }
                    }
                }
            }
        }.navigationTitle("Eventy Recap")
        .onChange(of:pages.map(\.id)){discard()}
        .onChange(of:plan.message){discard()}
        .onDisappear{discard()}
    }
    private func discard(){
        if let document {try? FileManager.default.removeItem(at:document)}
        document=nil
    }
    private func esc(_ value:String)->String {
        value.replacingOccurrences(of:"&",with:"&amp;").replacingOccurrences(of:"<",with:"&lt;").replacingOccurrences(of:">",with:"&gt;").replacingOccurrences(of:"\"",with:"&quot;")
    }
    private func generate() {
        let moments=selected
        let date=esc(event.startsAt.formatted(.dateTime.day().month(.wide).year().locale(Locale(identifier:"fr_FR"))))
        let title=esc(event.name)
        var cards=["<small>🦅 EVENTY / RECAP</small><h1>\(title)</h1><p>\(date)</p>"]
        let songs=plan.data.posts.filter{$0.kind=="song" && $0.visible}
        let votes=songs.reduce(0){$0+$1.yes}
        let passages=plan.data.doors.reduce(0){$0+$1.total}
        cards.append("<small>LA SOIRÉE EN CHIFFRES</small><h1>\(passages) passages</h1><p>\(songs.count) titres · \(votes) votes positifs</p>")
        cards += moments.map { p in
            let src=p.picture.flatMap{Data(base64Encoded:$0)?.base64EncodedString()}
            let picture=src.map{"<img alt=\"\" src=\"data:image/jpeg;base64,\($0)\">"} ?? ""
            return picture+"<p>\(esc(p.body))</p>"
        }
        let count=moments.filter{$0.kind=="photo"}.count
        cards.append("<small>BILLET SOUVENIR · SANS ACCÈS</small><h1>\(title)</h1><p>\(date) · \(count) photos · \(moments.count-count) messages</p><p>Merci d’avoir partagé cette soirée.</p>")
        let html="""
        <!doctype html><html lang="fr"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
        <meta http-equiv="Content-Security-Policy" content="default-src 'none'; img-src data:; style-src 'unsafe-inline'">
        <title>Eventy Memories · \(title)</title><style>
        *{box-sizing:border-box}html{scroll-snap-type:y mandatory}body{margin:0;color:white;background:#0a0a16;font:500 clamp(18px,3vw,34px)/1.32 system-ui}
        section{min-height:100svh;display:grid;place-items:center;scroll-snap-align:start;padding:5vw;background:radial-gradient(ellipse at 86% 30%,#503180,transparent 58%),linear-gradient(120deg,#132849,#0b0b1c)}
        article{width:min(900px,100%);padding:5vw;background:#ffffff0b;border:1px solid #fff3;border-radius:32px;text-align:center;overflow-wrap:anywhere}
        small{font-size:.54em;letter-spacing:.23em;color:#e5e1ff}p{white-space:pre-line}img{max-width:100%;max-height:54svh;border-radius:24px}
        @media(prefers-reduced-motion:no-preference){@supports(animation-timeline:view()){article{animation:appear linear both;animation-timeline:view();animation-range:entry 0% entry 90%}@keyframes appear{from{transform:translateY(30px) scale(.96);opacity:.2}}}}
        </style><body>
        """ + cards.enumerated().map { index,card in
            "<section><article>\(card)<small>\(index+1) / \(cards.count)</small></article></section>"
        }.joined()+"</body></html>"
        do {
            let url=FileManager.default.temporaryDirectory.appendingPathComponent("Eventy-Memories-\(UUID().uuidString).html")
            try Data(html.utf8).write(to:url,options:[.atomic,.completeFileProtection])
            document=url;error=""
        } catch {self.error="Création du fichier impossible."}
    }
}
