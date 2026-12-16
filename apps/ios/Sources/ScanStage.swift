import SwiftUI

/// Les quatre équerres partagent un seul tracé. Aucun minuteur en veille.
private struct LensCorners: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let arm = min(48, rect.width * 0.16)
        for sx: CGFloat in [-1, 1] {
            for sy: CGFloat in [-1, 1] {
                let x = sx > 0 ? rect.minX : rect.maxX
                let y = sy > 0 ? rect.minY : rect.maxY
                path.move(to: CGPoint(x: x, y: y + sy * arm))
                path.addLine(to: CGPoint(x: x, y: y))
                path.addLine(to: CGPoint(x: x + sx * arm, y: y))
            }
        }
        return path
    }
}

struct PulseLens: View {
    var locked = false
    var outdoor = false
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var appeared = false

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height) * 0.88
            let ink = locked ? LensPalette.champagne : LensPalette.ivory
            let stroke = StrokeStyle(lineWidth: outdoor ? 6 : 4, lineCap: .square, lineJoin: .miter)
            ZStack {
                LensCorners().stroke(.black.opacity(0.52), lineWidth: outdoor ? 9 : 6)
                LensCorners().stroke(ink, style: stroke)
                ForEach(0..<4) { i in
                    Rectangle().fill(LensPalette.champagne)
                        .frame(width: 3, height: 9)
                        .offset(y: -side / 2)
                        .rotationEffect(.degrees(Double(i) * 90))
                }
                if !locked {
                    Image(systemName: "plus").font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white.opacity(0.82))
                        .shadow(color: .black, radius: 1)
                }
            }
            .frame(width: side, height: side)
            .scaleEffect(reduced ? 1 : locked ? 0.93 : appeared ? 1 : 1.08)
            .opacity(appeared || reduced ? 1 : 0)
            .animation(reduced ? nil : .spring(duration: 0.32, bounce: 0.17), value: appeared)
            .animation(reduced ? nil : .spring(duration: 0.24, bounce: 0.12), value: locked)
            .position(x: geo.size.width / 2, y: geo.size.height / 2)
        }
        .onAppear { appeared = true }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct ScanStage<Controls: View>: View {
    let station: Station
    let door: String
    @Binding var leaving: Bool
    let compact: Bool
    let checking: Bool
    let outdoor: Bool
    let count: Int
    let burst: Bool
    let exitCompact:()->Void
    let last:String?
    let samples:[Date]
    let quality:String
    let notice: String
    let hint: ScanHint
    let slow: Bool
    let settings: () -> Void
    let manual: () -> Void
    @ViewBuilder let controls: () -> Controls
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.dynamicTypeSize) private var type
    @Environment(Desk.self) private var desk

    private var gate: some View {
        HStack(spacing: 10) {
            Button(action: settings) {
                HStack(spacing: 8) {
                    Image(systemName: "door.left.hand.open").foregroundStyle(LensPalette.champagne)
                    Text(door).lineLimit(1)
                    Image(systemName: "chevron.down").font(.caption2.bold())
                }.frame(minHeight: 44)
            }.buttonStyle(AuraPress()).accessibilityHint("Modifier la porte et l’accès par badge")
            Spacer(minLength: 0)
            Toggle("Sortie", isOn: $leaving).fixedSize().tint(.orange)
        }
        .font(.subheadline.weight(.semibold))
        .padding(.horizontal, 15).padding(.vertical, 3)
        .background(.black.opacity(outdoor ? 0.88 : 0.48), in: Capsule())
        .overlay { Capsule().strokeBorder(.white.opacity(0.18)) }
    }

    private var status: some View {
        VStack(spacing: 5) {
            if checking {
                HStack { ProgressView().tint(LensPalette.champagne); Text(slow ? "Connexion lente…" : "Vérification en cours…") }
            } else if hint != .ready {
                Label(hint == .multiple ? "Gardez un seul QR dans le cadre" : "Retirez le billet du cadre",
                      systemImage: hint == .multiple ? "square.stack" : "arrow.up.right")
                    .foregroundStyle(LensPalette.champagne)
            } else {
                Label(leaving ? "Enregistrer une sortie" : count > 0 ? "Entrée · \(count) place(s)" : "Présentez un billet",
                      systemImage: leaving ? "arrow.up.right" : "qrcode.viewfinder")
                    .foregroundStyle(leaving ? Color.orange : LensPalette.ivory)
                    .contentTransition(.opacity)
            }
            if !compact && !type.isAccessibilitySize {
                Text(checking ? "Attendez la confirmation" : hint != .ready ? "Puis présentez le billet à contrôler" : leaving ? "Le groupe pourra revenir" : burst ? "Rafale · Un QR à la fois" : "Un QR à la fois · Pincez pour zoomer")
                    .font(.caption.weight(.medium)).foregroundStyle(LensPalette.champagne)
            }
        }.font(.headline).multilineTextAlignment(.center)
            .shadow(color: .black, radius: 3, y: 1)
    }

    private var metrics: some View {
        HStack(spacing: 12) {
            if let n = station.inside {
                Label("\(n) sur place", systemImage: "person.2.fill").contentTransition(.numericText())
            }
            if let n = station.duplicates, n >= 3 {
                Label("\(n) doublons", systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            } else if let badge = station.badge, !badge.isEmpty {
                Label(badge, systemImage: "lock.fill").lineLimit(1).foregroundStyle(LensPalette.champagne)
            }
        }.font(.caption.bold().monospacedDigit()).shadow(color: .black, radius: 2)
    }

    private var warning: String {
        if !notice.isEmpty { return notice }
        if let peak = station.traffic.max(by: { $0.value < $1.value }),
           peak.value >= 4, peak.value * 2 > station.traffic.values.reduce(0,+) {
            return "\(peak.key) · \(peak.value) passages en 5 min · Renfort à prévoir"
        }
        return ""
    }

    var body: some View {
        GeometryReader { geo in
            let narrow = geo.size.width < 345
            let scroll = geo.size.height < 545 || type.isAccessibilitySize
            ScrollView {
                VStack(spacing: 10) {
                    if !compact && !desk.evening {
                        GateHeader(online: true, locked: checking)
                    } else {
                        HStack {
                            Text(desk.event?.name ?? "").lineLimit(1).font(.headline)
                            if desk.evening {
                                Spacer()
                                Button("Quitter") { desk.evening = false }.frame(minHeight: 44)
                            }
                        }
                    }
                    if !compact {gate.disabled(checking);metrics}
                    TimelineView(.periodic(from:.now,by:5)) { t in
                        HStack(spacing:10){
                            if compact, let last { Text(Entry.label(last)).foregroundStyle(LensPalette.champagne) }
                            Text("\(samples.filter{t.date.timeIntervalSince($0)<60}.count) scans / min")
                            Label(quality,systemImage:"wifi")
                        }.font(.caption.bold().monospacedDigit()).padding(8).background(.black.opacity(0.55),in:Capsule())
                    }
                    if !warning.isEmpty {
                        Text(warning).font(.caption.bold()).foregroundStyle(.orange).multilineTextAlignment(.center)
                    }
                    PulseLens(locked: checking, outdoor: outdoor)
                        .frame(minHeight: scroll ? 182 : 115, maxHeight: .infinity)
                    status
                    if compact {
                        Button("Quitter le plein écran",systemImage:"arrow.down.right.and.arrow.up.left",action:exitCompact).padding(10).liquid()
                    } else { controls() }
                    if !compact && !desk.evening {
                        Button(action: manual) {
                            Label("Photo ou saisie manuelle", systemImage: "photo.on.rectangle")
                                .font(.subheadline.weight(.medium)).frame(minHeight: 44)
                        }.buttonStyle(AuraPress()).disabled(checking)
                    }
                }
                .allowsHitTesting(!checking)
                .padding(.horizontal, narrow ? 6 : Layout.margin)
                .padding(.vertical, 8)
                .frame(maxWidth: 620, minHeight: geo.size.height, maxHeight: scroll ? nil : geo.size.height)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .foregroundStyle(LensPalette.ivory)
        .animation(reduced ? nil : .smooth(duration: 0.19), value: leaving)
        .animation(reduced ? nil : .smooth(duration: 0.18), value: station.inside)
    }
}
