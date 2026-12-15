import WidgetKit
import SwiftUI
import ActivityKit

@main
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
