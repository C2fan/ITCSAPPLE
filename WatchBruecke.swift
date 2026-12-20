import Foundation
import WatchConnectivity

// iPhone → Apple Watch: aktueller Stand (wie die Live-Aktivität) und die Lage-Verbindung an die Uhr geben.
final class WatchBruecke: NSObject, WCSessionDelegate {
    static let shared = WatchBruecke()
    private var letzt: [String: Any] = [:]
    override init() { super.init(); if WCSession.isSupported() { WCSession.default.delegate = self; WCSession.default.activate() } }
    func senden(_ j: [String: Any]) {
        guard WCSession.isSupported(), WCSession.default.activationState == .activated, WCSession.default.isPaired, WCSession.default.isWatchAppInstalled else { return }
        var x = letzt; for (k, v) in j { x[k] = v }; if (j["op"] as? String) == "end" { x = ["op": "end"] }
        x = x.filter { JSONSerialization.isValidJSONObject([$0.key: $0.value]) }; letzt = (j["op"] as? String) == "end" ? [:] : x
        x["t"] = Date().timeIntervalSince1970   // erzwingt die Übertragung, auch wenn sich sonst nichts geändert hat
        try? WCSession.default.updateApplicationContext(x)
        if WCSession.default.isReachable { WCSession.default.sendMessage(x, replyHandler: nil, errorHandler: nil) }
    }
    func session(_ s: WCSession, activationDidCompleteWith st: WCSessionActivationState, error: Error?) {}
    func sessionDidBecomeInactive(_ s: WCSession) {}
    func sessionDidDeactivate(_ s: WCSession) { WCSession.default.activate() }
}
