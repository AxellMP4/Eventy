import SwiftUI
import WatchConnectivity
import WatchKit

@main struct PulseWatch:App {
    @State private var meter=Counter()
    var body:some Scene {
        WindowGroup {
            TimelineView(.periodic(from:.now,by:30)){clock in
                if let at=meter.at,clock.date.timeIntervalSince(at)<900 {
                    TabView {
                    VStack(spacing:5) {
                        Label("SUR PLACE",systemImage:"waveform.path.ecg").font(.caption.bold()).foregroundStyle(.mint)
                        Text("\(meter.inside)").font(.system(size:45,weight:.bold,design:.rounded)).monospacedDigit().contentTransition(.numericText())
                        ProgressView(value:Double(meter.inside),total:Double(max(1,meter.expected,meter.inside))).tint(.mint)
                        Label("\(meter.alerts) alerte(s)",systemImage:"exclamationmark.triangle").foregroundStyle(meter.alerts>0 ? Color.orange:Color.secondary)
                        Text(at,style:.relative).font(.caption2)
                    }.padding(.horizontal)
                    VStack(spacing:7) {
                        Text("À venir").font(.caption.bold()).foregroundStyle(.orange)
                        Text("\(max(0,meter.expected-meter.arrived))").font(.largeTitle.bold()).monospacedDigit()
                        Text("\(meter.arrived) arrivées · \(meter.expected) prévues").font(.caption)
                        Text("\(meter.stations) postes").font(.caption)
                        Button("Relire"){meter.receive(WCSession.default.receivedApplicationContext)}
                    }
                    }.tabViewStyle(.page)
                } else {
                    VStack {Text("🦅  Pulse").font(.headline);Text("Ouvrez Activité → Pulse sur l’iPhone et activez le partage.").font(.caption)}
                }
            }.onAppear{meter.start()}
        }
    }
}
@Observable @MainActor private final class Counter:NSObject,WCSessionDelegate {
    var inside=0
    var expected=0
    var arrived=0
    var stations=0
    var alerts=0
    var at:Date?
    func start(){WCSession.default.delegate=self;WCSession.default.activate();receive(WCSession.default.receivedApplicationContext)}
    nonisolated func session(_ session:WCSession,activationDidCompleteWith state:WCSessionActivationState,error:Error?){
        receive(session.receivedApplicationContext)
    }
    nonisolated func session(_ session:WCSession,didReceiveApplicationContext context:[String:Any]){receive(context)}
    nonisolated func receive(_ data:[String:Any]){
        let n=data["inside"] as? Int ?? 0,total=data["expected"] as? Int ?? 0,count=data["alerts"] as? Int ?? 0
        let arrived=data["arrived"] as? Int ?? n,stations=data["stations"] as? Int ?? 0
        let date=data["at"] as? Date
        Task{@MainActor in
            if count>self.alerts, self.at != nil,let date,abs(date.timeIntervalSinceNow)<60 {WKInterfaceDevice.current().play(.notification)}
            self.arrived=arrived;self.stations=stations;self.inside=n;self.expected=total;self.alerts=count;self.at=date
        }
    }
}
