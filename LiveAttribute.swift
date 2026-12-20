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
        var zp9Url: String? = nil, zp9Tok: String? = nil, zp9Body: String? = nil   // was der Knopf an den Server schickt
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
    @Parameter(title: "Adresse") var url: String
    @Parameter(title: "Zugang") var tok: String
    @Parameter(title: "Inhalt") var body: String
    init() {}
    init(url: String, tok: String, body: String) { self.url = url; self.tok = tok; self.body = body }
    func perform() async throws -> some IntentResult {   // alles Nötige steckt im Knopf selbst – klappt in der App wie in der Widget-Erweiterung
        guard let u = URL(string: url), u.scheme == "https" else { return .result() }
        var r = URLRequest(url: u, timeoutInterval: 15); r.httpMethod = "POST"; r.setValue("application/json", forHTTPHeaderField: "Content-Type"); r.setValue(tok, forHTTPHeaderField: "X-ZBToken")
        r.httpBody = body.data(using: .utf8)
        let res = try await URLSession.shared.data(for: r)
        let code = (res.1 as? HTTPURLResponse)?.statusCode ?? 0, j = (try? JSONSerialization.jsonObject(with: res.0)) as? [String: Any]
        if code != 200 || j?["error"] != nil { throw NSError(domain: "ITCS", code: code, userInfo: [NSLocalizedDescriptionKey: (j?["error"] as? String) ?? "Abfahrauftrag nicht angekommen"]) }
        #if !(FASW || LAGEW || NURLIVE || ZUBW || VEREINW)   // in der App: Knopf sofort ausblenden
        for act in Activity<ITCSLiveAttribute>.activities where act.attributes.art == "zub" {
            var st = act.content.state; st.zp9 = nil; st.zp9Url = nil; st.zp9Body = nil; st.info = "✓ Abfahrauftrag gegeben"; await act.update(ActivityContent(state: st, staleDate: nil))
        }
        #endif
        return .result()
    }
}
#endif
#endif
