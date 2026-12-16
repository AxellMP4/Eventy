import WidgetKit
import SwiftUI
import ActivityKit

import AppIntents

@main struct EventyWidgets: WidgetBundle {
    var body:some Widget {
        EventyIsland()
        PulseWidget()
        AuraLock()
        if #available(iOS 18.0,*) { AuraControl() }
    }
}
struct EventyIsland: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for:DoorAttributes.self) { context in
            VStack(alignment:.leading,spacing:9) {
                HStack {
                    Text("🦅  Eventy · Entrées").font(.headline)
                    Spacer()
                    Text("\(context.state.entered) / \(context.state.expected)").monospacedDigit().bold()
                }
                bar(context.state)
                HStack {
                    Text(context.isStale ? "À actualiser dans Eventy" : "Dernière mise à jour")
                    Text(context.state.updated,style:.time)
                }.font(.caption)
            }.padding().activityBackgroundTint(.black).foregroundStyle(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { Text("🦅  Entrées").bold() }
                DynamicIslandExpandedRegion(.trailing) {
                    Text("\(context.state.entered) / \(context.state.expected)").monospacedDigit()
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack {
                        bar(context.state)
                        HStack {
                            Text(context.isStale ? "À actualiser" : "Point à")
                            Text(context.state.updated,style:.time)
                        }.font(.caption)
                    }
                }
            } compactLeading: { Text("🦅") }
              compactTrailing: {
                Text(context.isStale ? "…" : "\(context.state.entered)").monospacedDigit().foregroundStyle(.mint)
              } minimal: { Image(systemName:"ticket.fill").foregroundStyle(.mint) }
        }
    }

    private func bar(_ s: DoorAttributes.ContentState) -> some View {
        ProgressView(value:Double(s.entered),total:Double(max(1,s.expected,s.entered))).tint(.mint)
    }
}

struct PulseIntent:WidgetConfigurationIntent {
    static var title:LocalizedStringResource {"Eventy Pulse"}
    static var description:IntentDescription {"Collez le code privé généré dans Activité → Pulse → Widget."}
    @Parameter(title:"Code privé") var code:String?
    @Parameter(title:"Utiliser Cloudflare",default:false) var useCloudflare:Bool
    @Parameter(title:"Utiliser le portail Aura sur Vercel",default:false) var useAura:Bool
    static var parameterSummary: some ParameterSummary {
        When(\.$useCloudflare, .equalTo, true) {
            Summary {
                \.$code
                \.$useCloudflare
            }
        } otherwise: {
            Summary {
                \.$code
                \.$useCloudflare
                \.$useAura
            }
        }
    }

    var portal: String {
        if useCloudflare { return EventyPortal.cloudflare }
        return useAura ? EventyPortal.vercel : EventyPortal.netlify
    }
}
struct CountEntry:TimelineEntry {
    var date=Date.now
    var inside:Int?
    var alerts:Int?
}
struct CountProvider:AppIntentTimelineProvider {
    func placeholder(in context:Context)->CountEntry { CountEntry(inside:42,alerts:1) }
    func snapshot(for configuration:PulseIntent,in context:Context) async ->CountEntry {
        if context.isPreview {return placeholder(in:context)}
        return await read(configuration)
    }
    func timeline(for configuration:PulseIntent,in context:Context) async ->Timeline<CountEntry>{
        let entry=await read(configuration)
        return Timeline(entries:[entry,CountEntry(date:entry.date.addingTimeInterval(1800))],policy:.after(entry.date.addingTimeInterval(900)))
    }
    func read(_ configuration:PulseIntent) async -> CountEntry {
        guard let secret=configuration.code,secret.count==64,secret.allSatisfy(\.isHexDigit),
              let url=URL(string:configuration.portal + "/api/tv") else{return CountEntry()}
        var request=URLRequest(url:url,cachePolicy:.reloadIgnoringLocalCacheData,timeoutInterval:8)
        request.httpMethod="POST"
        request.setValue("application/json",forHTTPHeaderField:"Content-Type")
        request.httpBody=try? JSONEncoder().encode(["secret":secret,"kind":"widget"])
        struct Counters:Decodable{let inside,alerts:Int}
        guard let (data,_)=try? await URLSession.shared.data(for:request),let r=try? JSONDecoder().decode(Counters.self,from:data) else{return CountEntry()}
        return CountEntry(inside:r.inside,alerts:r.alerts)
    }
}
struct PulseWidget:Widget {
    var body:some WidgetConfiguration {
        AppIntentConfiguration(kind:"PulseCounts",intent:PulseIntent.self,provider:CountProvider()){entry in
            VStack(alignment:.leading,spacing:6){
                Text("🦅  PULSE").font(.caption.bold()).foregroundStyle(.mint)
                if let n=entry.inside,let alerts=entry.alerts {
                    Text("\(n) sur place").font(.headline.monospacedDigit())
                    Label("\(alerts) alerte(s)",systemImage:"bell.fill").font(.caption)
                    Text(entry.date,style:.time).font(.caption2)
                } else {Text("Associer dans Activité → Pulse").font(.caption)}
            }.privacySensitive().foregroundStyle(.white).widgetURL(URL(string:"eventy://activity"))
            .containerBackground(for:.widget){LinearGradient(colors:[.indigo,.black],startPoint:.topTrailing,endPoint:.bottomLeading)}
        }.configurationDisplayName("Pulse").description("Présences et alertes de l’événement.").supportedFamilies([.systemSmall,.systemMedium])
    }
}

struct AuraLock:Widget {
    var body:some WidgetConfiguration {
        AppIntentConfiguration(kind:"AuraLock",intent:PulseIntent.self,provider:CountProvider()){entry in
            VStack(alignment:.leading){
                Label("Eventy",systemImage:"waveform.path.ecg").font(.caption.bold())
                if let n=entry.inside {Text("\(n) sur place").bold().monospacedDigit()}
                else {Text("Ouvrir Activité")}
            }.privacySensitive().widgetURL(URL(string:"eventy://activity")).containerBackground(.clear,for:.widget)
        }.configurationDisplayName("Présences").supportedFamilies([.accessoryRectangular])
    }
}
@available(iOS 18.0,*)
struct AuraControl:ControlWidget {
    var body:some ControlWidgetConfiguration {
        StaticControlConfiguration(kind:"fr.axellmp4.eventy.scan") {
            ControlWidgetButton(action:AuraScannerIntent()){Label("Scanner",systemImage:"qrcode.viewfinder")}
        }.displayName("Scanner Eventy")
    }
}
