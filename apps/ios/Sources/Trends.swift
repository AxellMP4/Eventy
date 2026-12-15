import SwiftUI
import Charts

struct CapacityRing: View {
    let accepted: Int
    let capacity: Int?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var visible = false

    private var ratio: Double? {
        guard let capacity, capacity > 0 else { return nil }
        return min(1, Double(accepted) / Double(capacity))
    }

    var body: some View {
        ZStack {
            Circle().fill(RadialGradient(colors: [.black, .black, .white.opacity(0.08)],
                                         center: .center, startRadius: 0, endRadius: 43))
            Circle().stroke(.white.opacity(0.085), lineWidth: 6)
            if let ratio {
                Circle().trim(from: 0, to: visible || reduceMotion ? ratio : 0)
                    .stroke(AngularGradient(colors: [.ice, .mint, .ice], center: .center),
                            style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text(ratio, format: .percent.precision(.fractionLength(0)).rounded(rule: .down))
                    .font(.system(.headline, design: .rounded, weight: .bold))
                    .lineLimit(1).minimumScaleFactor(0.5).padding(7)
                    .contentTransition(.numericText())
            } else {
                Image(systemName: "ticket.fill").font(.title2).foregroundStyle(Color.ice)
            }
        }
        .frame(width: 78, height: 78).padding(3)
        .onAppear { visible = true }
        .animation(reduceMotion ? nil : .smooth(duration: 0.65), value: visible)
        .animation(reduceMotion ? nil : .smooth(duration: 0.4), value: ratio)
        .accessibilityHidden(true)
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
        for guest in people {
            guard let date = scans ? guest.usedAt : guest.submittedAt, date >= start, date <= .now else { continue }
            let day = calendar.dateComponents([.day],from:start,to:calendar.startOfDay(for:date)).day ?? 0
            if totals.indices.contains(day / width) { totals[day / width] += scans ? guest.arrived : 1 }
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
