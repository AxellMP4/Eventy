import AudioToolbox
import CoreHaptics
import UIKit

@MainActor
final class Feedback {
    static let shared = Feedback()
    enum Cue { case introduction, change, accepted, attention, blocked }

    private var engine: CHHapticEngine?
    private var player: (any CHHapticPatternPlayer)?
    private var revision = 0
    private var sounds: [String: SystemSoundID] = [:]

    func cancel() {
        revision += 1
        try? player?.stop(atTime: CHHapticTimeImmediate)
        player = nil
    }

    func play(_ cue: Cue) {
        cancel()
        guard UserDefaults.standard.object(forKey: "haptics") as? Bool != false,
              CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        let request = revision
        let start = ContinuousClock.now
        do {
            if engine == nil {
                let newEngine = try CHHapticEngine()
                newEngine.playsHapticsOnly = true
                newEngine.isAutoShutdownEnabled = true
                engine = newEngine
            }
            engine?.start { [weak self] error in
                Task { @MainActor in
                    guard let self, self.revision == request,
                          UIApplication.shared.applicationState == .active,
                          start.duration(to: .now) < .milliseconds(500) else { return }
                    if error != nil { self.fallback(cue); return }
                    do {
                        let pattern = try CHHapticPattern(events: self.events(cue), parameters: [])
                        self.player = try self.engine?.makePlayer(with: pattern)
                        try self.player?.start(atTime: CHHapticTimeImmediate)
                    } catch { self.fallback(cue) }
                }
            }
        } catch { fallback(cue) }
    }

    private func fallback(_ cue: Cue) {
        engine = nil
        switch cue {
        case .introduction: UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        case .change, .accepted: UINotificationFeedbackGenerator().notificationOccurred(.success)
        case .attention: UINotificationFeedbackGenerator().notificationOccurred(.warning)
        case .blocked: UINotificationFeedbackGenerator().notificationOccurred(.error)
        }
    }

    private func events(_ cue: Cue) -> [CHHapticEvent] {
        func pulse(_ time: Double, _ force: Float, _ edge: Float) -> CHHapticEvent {
            CHHapticEvent(eventType: .hapticTransient, parameters: [
                .init(parameterID: .hapticIntensity, value: force),
                .init(parameterID: .hapticSharpness, value: edge)
            ], relativeTime: time)
        }
        switch cue {
        case .introduction:
            // Soft attack, a crest as the colours spread, then two fading echoes.
            return [pulse(0, 0.32, 0.22),
                    CHHapticEvent(eventType: .hapticContinuous, parameters: [
                        .init(parameterID: .hapticIntensity, value: 0.43),
                        .init(parameterID: .hapticSharpness, value: 0.15),
                        .init(parameterID: .attackTime, value: 0.36),
                        .init(parameterID: .decayTime, value: 0.55),
                        .init(parameterID: .sustained, value: 0)
                    ], relativeTime: 0.06, duration: 0.96),
                    pulse(0.44, 0.72, 0.52), pulse(1.05, 0.30, 0.33), pulse(1.64, 0.16, 0.20)]
        case .change: return [pulse(0, 0.30, 0.35), pulse(0.09, 0.48, 0.60)]
        case .accepted: return [pulse(0, 0.48, 0.30), pulse(0.12, 0.84, 0.70)]
        case .attention: return [pulse(0, 0.60, 0.24), pulse(0.21, 0.60, 0.24)]
        case .blocked: return [pulse(0, 0.86, 0.70), pulse(0.10, 0.72, 0.62), pulse(0.20, 0.58, 0.52)]
        }
    }

    func scan(_ result: String, audible: Bool) {
        play(result == "valid" ? .accepted : result == "already_used" ? .attention : .blocked)
        guard audible else { return }
        let name = result == "valid" ? "Granted" : "Denied"
        if sounds[name] == nil, let url = Bundle.main.url(forResource: name, withExtension: "wav") {
            var id: SystemSoundID = 0
            if AudioServicesCreateSystemSoundID(url as CFURL, &id) == kAudioServicesNoError {
                sounds[name] = id
            }
        }
        if let sound = sounds[name] { AudioServicesPlaySystemSound(sound) }
    }
}
