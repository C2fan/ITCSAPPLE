import Foundation
#if canImport(ActivityKit)
import ActivityKit

// Live-Aktivität (Sperrbildschirm + Dynamic Island) – gemeinsam für App und Widget-Erweiterung.
// art: "reise" = Reisebegleiter (Fahrgastinfo), "terminal" = Fahrerterminal
@available(iOS 16.1, *)
struct ITCSLiveAttribute: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var linie: String
        var farbe: String
        var ziel: String
        var halt: String      // Ausstieg bzw. nächster Halt
        var zeit: Date        // Ankunft/Abfahrt dort (mit Verspätung)
        var dl: Int           // Verspätung in Sekunden
        var info: String      // z. B. „noch 4 Halte“, „Kurs 30207“
        var zp9: String? = nil   // 903 Zub (SC): Beschriftung des Knopfs „Abfahrauftrag“ – nur wenn gerade möglich
    }
    var art: String
    var titel: String
}

// 903 Abfahrauftrag (Zp 9) direkt aus der Live-Aktivität auf dem Sperrbildschirm. Läuft in der App (auch im Hintergrund) –
// sie schickt den Auftrag mit den Angaben, die die Zub-Seite zuletzt mitgegeben hat (Adresse, Zugang, Halt).
#if canImport(AppIntents)
import AppIntents
@available(iOS 17.0, *)
struct Zp9Intent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Abfahrauftrag (Zp 9)"
    static var description = IntentDescription("Gibt den Abfahrauftrag für den aktuellen Halt.")
    init() {}
    func perform() async throws -> some IntentResult {
        guard let a = UserDefaults.standard.dictionary(forKey: "zp9Aktion"), let us = a["url"] as? String, let u = URL(string: us) else { return .result() }
        var r = URLRequest(url: u, timeoutInterval: 15); r.httpMethod = "POST"; r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        for (k, v) in (a["hdr"] as? [String: String]) ?? [:] { r.setValue(v, forHTTPHeaderField: k) }
        r.httpBody = (a["body"] as? String)?.data(using: .utf8)
        if let res = try? await URLSession.shared.data(for: r), (res.1 as? HTTPURLResponse)?.statusCode == 200 {
            UserDefaults.standard.removeObject(forKey: "zp9Aktion")
            #if !(FASW || LAGEW || NURLIVE || ZUBW || VEREINW)   // nur in der App (in der Widget-Erweiterung läuft das nie)
            for act in Activity<ITCSLiveAttribute>.activities where act.attributes.art == "zub" {   // Knopf ausblenden, Hinweis zeigen
                var st = act.content.state; st.zp9 = nil; st.info = "✓ Abfahrauftrag gegeben"; await act.update(ActivityContent(state: st, staleDate: nil))
            }
            #endif
        }
        return .result()
    }
}
#endif
#endif
