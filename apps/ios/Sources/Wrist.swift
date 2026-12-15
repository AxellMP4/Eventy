import WatchConnectivity
import Foundation

@MainActor final class Wrist:NSObject,WCSessionDelegate {
    static let shared=Wrist()
    private var latest:[String:Any]=[:]
    func clear() {
        latest=["active":false]
        transmit()
    }
    func push(_ report:PulseReport) {
        latest=["active":true,"inside":report.inside,"expected":report.expected,"arrived":report.arrived,"stations":report.stations,"alerts":report.open,"at":Date.now]
        transmit()
    }
    private func transmit(){
        guard WCSession.isSupported() else{return}
        let session=WCSession.default
        if session.activationState != .activated {session.delegate=self;session.activate();return}
        guard session.isPaired,session.isWatchAppInstalled else{return}
        try? session.updateApplicationContext(latest)
    }
    nonisolated func session(_ session:WCSession,activationDidCompleteWith state:WCSessionActivationState,error:Error?){
        if state == .activated {Task{@MainActor in self.transmit()}}
    }
    nonisolated func sessionDidBecomeInactive(_ session:WCSession){}
    nonisolated func sessionDidDeactivate(_ session:WCSession){session.activate()}
}
extension Desk {
    func sendToWatch() async {
        guard UserDefaults.standard.bool(forKey:"pulseWatch"),!demo,!expired,event?.delegation==nil else{return}
        guard let id=activeID,let next=try? await report(id),id==activeID,!Task.isCancelled,
              !expired,UserDefaults.standard.bool(forKey:"pulseWatch") else{return}
        Wrist.shared.push(next)
    }
}
