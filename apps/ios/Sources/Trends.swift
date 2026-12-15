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
    let end: Date
    let count: Int
    var caption: String {
        let format = Date.FormatStyle.dateTime.day().month(.abbreviated).year().locale(Locale(identifier:"fr_FR"))
        return date == end ? date.formatted(format) : date.formatted(format) + " – " + end.formatted(format)
    }
}

struct Trend: View {
    let people: [Guest]
    @Environment(\.accessibilityReduceMotion) private var staticMotion
    @State private var scans = false
    @State private var selected: Int?
    @State private var visible = false
    private var tint: Color { scans ? .mint : .ice }
    @State private var period = Period.week
    @AppStorage("haptics") private var haptics = true
    private enum Period: String, CaseIterable {
        case week = "7 jours"
        case month = "30 jours"
        case all = "Tout"
    }

    private var series: [Sample] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for:.now)
        let dates = scans ? people.compactMap(\.usedAt) : people.map(\.submittedAt)
        let earliest = calendar.startOfDay(for:dates.min() ?? today)
        let span = max(1, (calendar.dateComponents([.day],from:earliest,to:today).day ?? 0) + 1)
        let days = period == .week ? 7 : period == .month ? 30 : span
        // Pour un historique long, regrouper les dates en 60 intervalles au maximum.
        let width = (days + 59) / 60
        let count = (days + width - 1) / width
        let start = calendar.date(byAdding:.day,value:1-days,to:today) ?? today
        var totals = Array(repeating:0,count:count)
        for date in dates where date >= start && date <= .now {
            let day = calendar.dateComponents([.day],from:start,to:calendar.startOfDay(for:date)).day ?? 0
            if totals.indices.contains(day / width) { totals[day / width] += 1 }
        }
        return totals.indices.map { index in
            let date = calendar.date(byAdding:.day,value:index * width,to:start) ?? start
            let end = calendar.date(byAdding:.day,value:min(days,(index+1)*width)-1,to:start) ?? date
            return Sample(id:index,date:date,end:end,count:totals[index])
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
                        Text("\(point.caption) · \(point.count)")
                            .font(.caption).foregroundStyle(tint)
                    } else {
                        Text("\(points.reduce(0) { $0 + $1.count }) sur la période")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Picker("Indicateur",selection:$scans) {
                    Image(systemName:"person.2.fill").accessibilityLabel("Inscriptions").tag(false)
                    Image(systemName:"qrcode.viewfinder").accessibilityLabel("Entrées").tag(true)
                }.pickerStyle(.segmented).frame(width:106)
            }
            Picker("Période",selection:$period) {
                ForEach(Period.allCases,id:\.self) { Text($0.rawValue).tag($0) }
            }.pickerStyle(.segmented)
            plot(points)
                .frame(height:105)
                .mask(alignment:.leading) { Rectangle().scaleEffect(x:visible || staticMotion ? 1 : 0,y:1,anchor:.leading) }
                .animation(staticMotion ? nil : .easeOut(duration:0.7),value:visible)
                .animation(staticMotion ? nil : .smooth(duration:0.38),value:points)
        }.padding(17).panel()
        .contextMenu {
            Button("Inscriptions",systemImage:"person.2") { scans = false }
            Button("Entrées",systemImage:"qrcode.viewfinder") { scans = true }
            Divider()
            ForEach(Period.allCases,id:\.self) { range in
                Button(range.rawValue,systemImage:range == period ? "checkmark" : "calendar") { period = range }
            }
        }
        .sensoryFeedback(.selection,trigger:selected) { _, value in value != nil && haptics }
        .sensoryFeedback(.selection,trigger:period) { _,_ in haptics }
        .onAppear { visible = true }
        .onChange(of:scans) { selected = nil }
        .onChange(of:period) { selected = nil }
        .onChange(of:points.first?.date) { selected = nil }
    }

    private func plot(_ points:[Sample]) -> some View {
        let top = max(1,points.map(\.count).max() ?? 1)
        let last = points.count - 1
        let ticks = last < 7 ? Array(0...last) : (0...3).map { $0 * last / 3 }
        return Chart {
            ForEach(points) { sample in
                AreaMark(x:.value("Jour",sample.id),y:.value("Nombre",sample.count))
                    .interpolationMethod(.monotone)
                    .foregroundStyle(LinearGradient(colors:[tint.opacity(0.38),tint.opacity(0.01)],startPoint:.top,endPoint:.bottom))
                LineMark(x:.value("Jour",sample.id),y:.value("Nombre",sample.count))
                    .interpolationMethod(.monotone)
                    .lineStyle(StrokeStyle(lineWidth:2.5,lineCap:.round)).foregroundStyle(tint)
                    .accessibilityLabel(Text(sample.caption))
                    .accessibilityValue(Text(String(sample.count)))
                if selected == sample.id || (selected == nil && sample.id == last) {
                    PointMark(x:.value("Jour",sample.id),y:.value("Nombre",sample.count)).foregroundStyle(tint).symbolSize(50)
                }
            }
            if let selected {
                RuleMark(x:.value("Jour choisi",selected)).foregroundStyle(tint.opacity(0.45))
            }
        }
        .chartXScale(domain:0...max(1,last),range:.plotDimension(startPadding:16,endPadding:16))
        .chartYScale(domain:0...top,range:.plotDimension(startPadding:5,endPadding:7))
        .chartXSelection(value:$selected)
        .chartXAxis {
            AxisMarks(values:ticks) { value in
                if let i = value.as(Int.self), points.indices.contains(i) {
                    AxisValueLabel {
                        if period == .week {
                            Text(points[i].date,format:.dateTime.weekday(.abbreviated)).font(.caption2)
                        } else {
                            Text(points[i].date,format:.dateTime.day().month(.twoDigits)).font(.caption2)
                        }
                    }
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
