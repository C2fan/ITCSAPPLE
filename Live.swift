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
                                                zp9: (j["aktion"] as? [String: Any])?["label"] as? String)
        if let ak = j["aktion"] as? [String: Any] { UserDefaults.standard.set(ak, forKey: "zp9Aktion") } else if text(j["art"]) == "zub" { UserDefaults.standard.removeObject(forKey: "zp9Aktion") }   // 903
        let inhalt = ActivityContent(state: st, staleDate: st.zeit.addingTimeInterval(20 * 60))
        let art = text(j["art"]).isEmpty ? "reise" : text(j["art"])
        if let a = Activity<ITCSLiveAttribute>.activities.first(where: { $0.attributes.art == art }) {
            Task { await a.update(inhalt) }
        } else if ActivityAuthorizationInfo().areActivitiesEnabled {
            _ = try? Activity.request(attributes: ITCSLiveAttribute(art: art, titel: text(j["titel"])), content: inhalt, pushType: nil)
        }
    }
}
