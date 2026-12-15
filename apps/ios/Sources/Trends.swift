import SwiftUI
import Charts

struct Dial: View {
    let label: String
    let value: Int
    let total: Int?
    let tint: Color
    let symbol: String
    @Environment(\.accessibilityReduceMotion) private var staticMotion
    @Environment(\.dynamicTypeSize) private var type
    @State private var visible = false
    private var ratio: Double {
        guard let total, total > 0 else { return 0 }
        return min(1,Double(value)/Double(total))
    }
    var body: some View {
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment:.leading)) : AnyLayout(HStackLayout(spacing:12))
        layout {
            ZStack {
                Circle().stroke(tint.opacity(0.12),lineWidth:5)
                Circle().trim(from:0,to:visible || staticMotion ? ratio : 0)
                    .stroke(AngularGradient(colors:[tint.opacity(0.65),tint,tint],center:.center),
                            style:StrokeStyle(lineWidth:5,lineCap:.round))
                    .rotationEffect(.degrees(-90))
                Image(systemName:symbol).font(.body.bold()).foregroundStyle(tint)
            }.frame(width:44,height:44)
            .animation(staticMotion ? nil : .smooth(duration:0.7),value:visible)
            .animation(staticMotion ? nil : .smooth(duration:0.45),value:ratio)
            VStack(alignment:.leading,spacing:3) {
                Text(label).font(.caption.weight(.medium)).foregroundStyle(.secondary)
                HStack(alignment:.firstTextBaseline,spacing:3) {
                    Text(value,format:.number).font(.system(.title2,design:.rounded,weight:.bold))
                        .contentTransition(.numericText()).animation(staticMotion ? nil : .smooth,value:value)
                    if let total { Text("/ \(total)").font(.caption.weight(.semibold)).foregroundStyle(.secondary) }
                }.monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
            }
        }.frame(maxWidth:.infinity,alignment:.leading).padding(15).panel()
        .onAppear { visible = true }
        .accessibilityElement(children:.ignore).accessibilityLabel(label)
        .accessibilityValue(total.map { "\(value) sur \($0)" } ?? String(value))
    }
}

private struct Sample: Identifiable, Equatable {
    let id: Int
    let date: Date
    let count: Int
}

struct Trend: View {
    let people: [Guest]
    @Environment(\.accessibilityReduceMotion) private var staticMotion
    @State private var scans = false
    @State private var selected: Int?
    @State private var visible = false
    private var tint: Color { scans ? .mint : .ice }
    // Sept jours civils, y compris les jours sans enregistrement.
    private var series: [Sample] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for:.now)
        let dates = scans ? people.compactMap(\.usedAt) : people.map(\.submittedAt)
        let counts = Dictionary(grouping:dates) { calendar.startOfDay(for:$0) }.mapValues(\.count)
        return (0...6).map { i in
            let date = calendar.date(byAdding:.day,value:i-6,to:today) ?? today
            return Sample(id:i,date:date,count:counts[date] ?? 0)
        }
    }
    var body: some View {
        let points = series
        let point = points.first { $0.id == selected }
        VStack(alignment:.leading,spacing:9) {
            HStack {
                VStack(alignment:.leading,spacing:3) {
                    Text(scans ? "Entrées" : "Inscriptions").font(.headline)
                    if let point {
                        Text("\(point.date.formatted(.dateTime.day().month(.wide).locale(Locale(identifier:"fr_FR")))) · \(point.count)")
                            .font(.caption).foregroundStyle(tint)
                    } else {
                        Text("\(points.reduce(0) { $0 + $1.count }) sur les 7 derniers jours")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Picker("Indicateur",selection:$scans) {
                    Image(systemName:"person.2.fill").accessibilityLabel("Inscriptions").tag(false)
                    Image(systemName:"qrcode.viewfinder").accessibilityLabel("Entrées").tag(true)
                }.pickerStyle(.segmented).frame(width:106)
            }
            plot(points)
                .frame(height:105)
                .mask(alignment:.leading) { Rectangle().scaleEffect(x:visible || staticMotion ? 1 : 0,y:1,anchor:.leading) }
                .animation(staticMotion ? nil : .easeOut(duration:0.7),value:visible)
                .animation(staticMotion ? nil : .smooth(duration:0.38),value:points)
        }.padding(17).panel()
        .onAppear { visible = true }
        .onChange(of:scans) { selected = nil }
    }

    private func plot(_ points:[Sample]) -> some View {
        let top = max(1,points.map(\.count).max() ?? 1)
        return Chart {
            ForEach(points) { sample in
                AreaMark(x:.value("Jour",sample.id),y:.value("Nombre",sample.count))
                    .interpolationMethod(.monotone)
                    .foregroundStyle(LinearGradient(colors:[tint.opacity(0.38),tint.opacity(0.01)],startPoint:.top,endPoint:.bottom))
                LineMark(x:.value("Jour",sample.id),y:.value("Nombre",sample.count))
                    .interpolationMethod(.monotone)
                    .lineStyle(StrokeStyle(lineWidth:2.5,lineCap:.round)).foregroundStyle(tint)
                    .accessibilityLabel(Text(sample.date,format:.dateTime.weekday(.wide).day()))
                    .accessibilityValue(Text(String(sample.count)))
                if selected == sample.id || (selected == nil && sample.id == 6) {
                    PointMark(x:.value("Jour",sample.id),y:.value("Nombre",sample.count)).foregroundStyle(tint).symbolSize(50)
                }
            }
            if let selected {
                RuleMark(x:.value("Jour choisi",selected)).foregroundStyle(tint.opacity(0.45))
            }
        }
        .chartXScale(domain:0...6,range:.plotDimension(startPadding:16,endPadding:16))
        .chartYScale(domain:0...top,range:.plotDimension(startPadding:5,endPadding:7))
        .chartXSelection(value:$selected)
        .chartXAxis {
            AxisMarks(values:Array(0...6)) { value in
                if let i = value.as(Int.self), points.indices.contains(i) {
                    AxisValueLabel { Text(points[i].date,format:.dateTime.weekday(.abbreviated)).font(.caption2) }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position:.trailing,values:top>1 ? [0,top/2,top] : [0,top]) { _ in
                AxisGridLine(stroke:StrokeStyle(lineWidth:0.5,dash:[3,4]))
                AxisValueLabel()
            }
        }
    }
}
