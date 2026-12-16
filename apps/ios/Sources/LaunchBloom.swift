import SwiftUI

/// The authenticated workspace loads underneath the introduction.
struct LaunchBloom: View {
    @Environment(\.accessibilityReduceMotion) private var systemMotion
    @AppStorage("echoMotion") private var motion=1
    private var reduceMotion:Bool {systemMotion || motion==0 || EchoMotion.constrained}
    @Environment(\.scenePhase) private var phase
    @AppStorage("introFeedback") private var introFeedback = true
    @State private var expanded = false
    @State private var fading = false
    let finish: () -> Void

    private let colors: [Color] = [
        Color(red: 0.39, green: 0.83, blue: 1), Color(red: 0.57, green: 0.47, blue: 1),
        Color(red: 1, green: 0.49, blue: 0.77), Color(red: 1, green: 0.76, blue: 0.48),
        Color(red: 0.48, green: 1, blue: 0.84)
    ]

    var body: some View {
        Button(action: finish) {
            GeometryReader { proxy in
                let side = min(proxy.size.width, proxy.size.height)
                ZStack {
                    Color.black
                    ForEach(colors.indices, id: \.self) { i in
                        let angle = Double(i) * 2 * .pi / Double(colors.count) - 2.24
                        let reach = side * (expanded ? (motion==2 ? 0.66 : 0.51) : 0.12)
                        Circle()
                            .fill(RadialGradient(colors: [colors[i].opacity(0.94), colors[i].opacity(0.4), colors[i].opacity(0)],
                                                 center: .center, startRadius: 0, endRadius: side * 0.61))
                            .frame(width: side * 1.22, height: side * 1.22)
                            .scaleEffect(expanded ? 1.55 : 0.48)
                            .offset(x: cos(angle) * reach, y: sin(angle) * reach * 1.46)
                            .opacity(expanded ? 0.56 : 0.86)
                            .blendMode(.screen)
                    }
                    if !reduceMotion {
                        sparks(side: side)
                    }
                    Image("Eagle")
                        .resizable().scaledToFit()
                        .frame(width: side * 0.46, height: side * 0.46)
                        .accessibilityHidden(true)
                        .scaleEffect(expanded ? 1.09 : 0.91)
                        .shadow(color: .black.opacity(0.4), radius: 9, y: 5)
                }
                .frame(width: proxy.size.width, height: proxy.size.height)
                .clipped()
                .contentShape(Rectangle())
            }
        }
        .buttonStyle(.plain)
        .ignoresSafeArea()
        .accessibilityLabel("Eventy, passer l’introduction")
        .accessibilityIdentifier("eventy-intro")
        .opacity(fading ? 0 : 1)
        .onDisappear { Feedback.shared.cancel() }
        .onChange(of: phase) { _, value in
            if value == .background { finish() }
        }
        .task(id: phase == .active) {
            guard phase == .active else { return }
            do {
                if !reduceMotion && !expanded {
                    if introFeedback { Feedback.shared.play(.introduction) }
                    try await Task.sleep(for: .milliseconds(440))
                    withAnimation(.timingCurve(0.12, 0.74, 0.24, 1, duration: 2.25)) { expanded = true }
                }
                try await Task.sleep(for: .milliseconds(reduceMotion ? 300 : 2160))
                withAnimation(.easeOut(duration: reduceMotion ? 0.25 : 0.50)) { fading = true }
                try await Task.sleep(for: .milliseconds(reduceMotion ? 250 : 500))
                finish()
            } catch { return }
        }
    }

    private func sparks(side: CGFloat) -> some View {
        Canvas { context, size in
            for i in 0..<72 {
                let angle = Double(i) * 2.39996
                let reach = side * (0.18 + CGFloat(i * 43 % 71) / 110)
                let r = CGFloat(1 + i % 4) * 0.42
                let x = size.width / 2 + reach * cos(angle)
                let y = size.height / 2 + reach * sin(angle) * 1.3
                let dot = CGRect(x: x-r, y: y-r, width: r*2, height: r*2)
                context.fill(Path(ellipseIn: dot), with: .color(i.isMultiple(of: 3) ? .white : colors[i % colors.count]))
            }
        }
        .scaleEffect(expanded ? 1.23 : 0.09)
        .opacity(expanded ? 0.72 : 0)
    }
}
