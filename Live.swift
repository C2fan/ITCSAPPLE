import Foundation
import ActivityKit

// Live-Aktivität starten / aktualisieren / beenden – die Seite schickt dafür Nachrichten an „itcsLive“.
// Die Uhr zählt auf dem Sperrbildschirm von selbst herunter; neue Verspätungen kommen, sobald die App läuft
// (Fahrerterminal: immer, weil es im Hintergrund weiterläuft; Fahrgastinfo: wenn die App offen ist oder iOS sie kurz weckt).
@available(iOS 16.2, *)
enum LiveAkt {
    static func zahl(_ v: Any?) -> Double? { (v as? NSNumber)?.doubleValue ?? (v as? String).flatMap(Double.init) }
    static func text(_ v: Any?) -> String { (v as? String) ?? "" }

    // Reisebegleiter, deren Ankunft über 15 Minuten her ist, vom Sperrbildschirm nehmen (falls die Seite das Ende nicht mehr melden konnte)
    static func aufraeumen() {
        Task { for a in Activity<ITCSLiveAttribute>.activities where a.attributes.art == "reise" && a.content.state.zeit < Date().addingTimeInterval(-15 * 60) {
            await a.end(nil, dismissalPolicy: .immediate) } }
    }

    static let tokenNeu = Notification.Name("itcsLiveTok")
    static var beobachtet = Set<String>()
    static func tokenBeobachten(_ a: Activity<ITCSLiveAttribute>) {   // 875: Schlüssel an die Seite geben, die ihn beim Server anmeldet
        func melden(_ d: Data) { let hex = d.map { String(format: "%02x", $0) }.joined()
            DispatchQueue.main.async { NotificationCenter.default.post(name: tokenNeu, object: nil, userInfo: ["tok": hex, "art": a.attributes.art]) } }
        if let d = a.pushToken { melden(d) }
        guard !beobachtet.contains(a.id) else { return }; beobachtet.insert(a.id)
        Task { for await d in a.pushTokenUpdates { melden(d) } }
    }

    static func run(_ j: [String: Any]) {
        let op = text(j["op"])
        if op == "aufraeumen" { aufraeumen(); return }   // nur beim Start der Seite, nicht bei jeder Aktualisierung
        if op == "end" {
            let art = text(j["art"])
            Task { for a in Activity<ITCSLiveAttribute>.activities where art.isEmpty || a.attributes.art == art { await a.end(nil, dismissalPolicy: .immediate) } }
            return
        }
        let ms = zahl(j["zeit"]) ?? Date().timeIntervalSince1970 * 1000
        let st = ITCSLiveAttribute.ContentState(linie: text(j["linie"]), farbe: text(j["farbe"]).isEmpty ? "#1e6fd8" : text(j["farbe"]),
                                                ziel: text(j["ziel"]), halt: text(j["halt"]), zeit: Date(timeIntervalSince1970: ms / 1000),
                                                dl: Int(zahl(j["dl"]) ?? 0), info: text(j["info"]),
                                                zp9: (j["aktion"] as? [String: Any])?["label"] as? String,
                                                zp9Url: (j["aktion"] as? [String: Any])?["url"] as? String,
                                                zp9Tok: ((j["aktion"] as? [String: Any])?["hdr"] as? [String: Any])?["X-ZBToken"] as? String,
                                                zp9Body: (j["aktion"] as? [String: Any])?["body"] as? String)   // 903
        let art = text(j["art"]).isEmpty ? "reise" : text(j["art"])
        let inhalt = ActivityContent(state: st, staleDate: art == "zub" ? Date().addingTimeInterval(3 * 60) : st.zeit.addingTimeInterval(20 * 60))   // Zub: ohne App-Nachricht nach 3 Min. „nicht mehr aktuell“
        if let a = Activity<ITCSLiveAttribute>.activities.first(where: { $0.attributes.art == art }) {
            Task { await a.update(inhalt) }; if art == "zub" { tokenBeobachten(a) }
        } else if ActivityAuthorizationInfo().areActivitiesEnabled {
            // 875 Zub: mit Push-Schlüssel – der Server hält die Anzeige dann aktuell, auch wenn die App zu ist
            let a = (art == "zub" ? try? Activity.request(attributes: ITCSLiveAttribute(art: art, titel: text(j["titel"])), content: inhalt, pushType: .token) : nil)
                ?? (try? Activity.request(attributes: ITCSLiveAttribute(art: art, titel: text(j["titel"])), content: inhalt, pushType: nil))
            if let a, art == "zub" { tokenBeobachten(a) }
        }
    }
}
