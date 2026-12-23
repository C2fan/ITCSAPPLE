import SwiftUI
import WatchConnectivity
import WatchKit
import WidgetKit

// Countdown – nach der Zeit weiter hochzählen (rot mit „+“) statt 0:00
private func wTimerW(_ z: Date) -> Text { z > Date() ? Text(z, style: .timer) : (Text("+") + Text(z, style: .timer)).foregroundColor(.red) }

// Apple-Watch-App (881 Zub · 953 Reisebegleiter · 962 Lage). Die iPhone-App schickt den aktuellen Stand (wie für die Live-Aktivität)
// über WatchConnectivity; Aktionen (z. B. Zp 9) schickt die Uhr selbst an den Server – mit den Angaben, die die iPhone-App mitgibt.

final class UhrDaten: NSObject, ObservableObject, WCSessionDelegate {
    static let shared = UhrDaten()
    @Published var d: [String: Any] = [:]
    @Published var lage: [String: Any]? = nil
    @Published var meldung: String? = nil
    private var gewarnt = ""

    override init() {
        super.init()
        if let s = UserDefaults.standard.dictionary(forKey: "stand") { d = s }
        if WCSession.isSupported() { WCSession.default.delegate = self; WCSession.default.activate() }
    }
    func session(_ s: WCSession, activationDidCompleteWith st: WCSessionActivationState, error: Error?) { if !s.receivedApplicationContext.isEmpty { neu(s.receivedApplicationContext) } }
    func session(_ s: WCSession, didReceiveApplicationContext c: [String: Any]) { neu(c) }
    func session(_ s: WCSession, didReceiveMessage m: [String: Any]) { neu(m) }
    private func neu(_ c: [String: Any]) {
        DispatchQueue.main.async {
            if (c["op"] as? String) == "end" { self.d = [:]; UserDefaults.standard.removeObject(forKey: "stand"); self.zifferblatt(); return }
            self.d = c; UserDefaults.standard.set(c, forKey: "stand"); self.zifferblatt()
            let h = (c["halt"] as? String ?? "") + (c["art"] as? String ?? "")
            if let z = self.zeit, z.timeIntervalSinceNow < 150, z.timeIntervalSinceNow > -60, self.gewarnt != h { self.gewarnt = h; WKInterfaceDevice.current().play(.notification) }   // kurz vor Ankunft/Abfahrt vibrieren
            if c["lageApi"] != nil { Task { await self.lageLaden() } }
        }
    }
    func zifferblatt() {   // 947 Stand für die Anzeige auf dem Zifferblatt ablegen
        var x: [String: Any] = [:]; for k in ["linie", "farbe", "ziel", "halt", "dl", "art"] { if let v = d[k] { x[k] = v } }
        if let z = zeit { x["zeit"] = z.timeIntervalSince1970 * 1000 }
        if let l = lage { x["lageFz"] = (l["fz"] as? Int) ?? 0; x["lageSpaet"] = (l["spaet"] as? Int) ?? 0; x["lageNotruf"] = (l["notruf"] as? Int) ?? 0 }
        Ablage.setzen(try? JSONSerialization.data(withJSONObject: x), "uhrStand"); WidgetCenter.shared.reloadAllTimelines()
    }
    var zeit: Date? { (d["zeit"] as? Double).map { Date(timeIntervalSince1970: $0 / 1000) } ?? (d["zeit"] as? Int).map { Date(timeIntervalSince1970: Double($0) / 1000) } }
    func t(_ k: String) -> String { d[k] as? String ?? "" }

    @MainActor func lageLaden() async {
        guard let api = d["lageApi"] as? String, let k = d["lageK"] as? String, var u = URLComponents(string: api) else { return }
        u.queryItems = [URLQueryItem(name: "a", value: "lagew"), URLQueryItem(name: "k", value: k)]
        guard let url = u.url, let res = try? await URLSession.shared.data(from: url) else { return }
        lage = (try? JSONSerialization.jsonObject(with: res.0)) as? [String: Any]; zifferblatt()
    }
    @MainActor func aktion() async {
        guard let a = d["aktion"] as? [String: Any], let us = a["url"] as? String, let u = URL(string: us) else { return }
        var r = URLRequest(url: u, timeoutInterval: 15); r.httpMethod = "POST"; r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        for (k, v) in (a["hdr"] as? [String: String]) ?? [:] { r.setValue(v, forHTTPHeaderField: k) }
        r.httpBody = (a["body"] as? String)?.data(using: .utf8)
        guard let res = try? await URLSession.shared.data(for: r) else { meldung = "Keine Verbindung"; WKInterfaceDevice.current().play(.failure); return }
        let code = (res.1 as? HTTPURLResponse)?.statusCode ?? 0, j = (try? JSONSerialization.jsonObject(with: res.0)) as? [String: Any]
        if code == 200 && j?["error"] == nil { meldung = "✓ " + (a["ok"] as? String ?? "Gesendet"); WKInterfaceDevice.current().play(.success); var x = d; x["aktion"] = nil; d = x }
        else { meldung = (j?["error"] as? String) ?? "Fehler \(code)"; WKInterfaceDevice.current().play(.failure) }
    }
}

func farbe(_ hex: String) -> Color {
    var s = hex.trimmingCharacters(in: .whitespaces); if s.hasPrefix("#") { s.removeFirst() }
    if s.count == 3 { s = s.map { "\($0)\($0)" }.joined() }
    let v = UInt64(s, radix: 16) ?? 0x1e6fd8
    return Color(red: Double((v >> 16) & 0xff) / 255, green: Double((v >> 8) & 0xff) / 255, blue: Double(v & 0xff) / 255)
}

struct UhrStand: View {
    @ObservedObject var u = UhrDaten.shared
    @State private var frage = false
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                if u.d.isEmpty || u.t("art") == "lage" && u.d["linie"] == nil {
                    if u.t("art") != "lage" {
                        Image(systemName: "applewatch.radiowaves.left.and.right").font(.title2)
                        Text(LEER).font(.footnote).foregroundColor(.secondary)
                    }
                } else {
                    HStack(spacing: 6) {
                        Text(u.t("linie")).font(.system(size: 14, weight: .heavy)).padding(.horizontal, 6).padding(.vertical, 2).background(RoundedRectangle(cornerRadius: 5).fill(farbe(u.t("farbe")))).foregroundColor(.white)
                        Text(u.t("ziel")).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                    }
                    Text(u.t("art") == "reise" ? "Ausstieg" : "Nächster Halt").font(.system(size: 11)).foregroundColor(.secondary)
                    Text(u.t("halt")).font(.system(size: 17, weight: .bold)).lineLimit(2)
                    if let z = u.zeit {
                        HStack(alignment: .firstTextBaseline) {
                            wTimerW(z).font(.system(size: 26, weight: .heavy)).monospacedDigit()
                            Spacer()
                            let dl = (u.d["dl"] as? Int) ?? Int((u.d["dl"] as? Double) ?? 0)
                            Text(dl >= 60 ? "+\(dl / 60)" : "pünktl.").font(.system(size: 13, weight: .bold)).foregroundColor(dl >= 180 ? .red : dl >= 60 ? .orange : .green)
                        }
                    }
                    if !u.t("info").isEmpty { Text(u.t("info")).font(.system(size: 11)).foregroundColor(.secondary) }
                    if let a = u.d["aktion"] as? [String: Any], let l = a["label"] as? String {
                        Button(l) { frage = true }.tint(.green).padding(.top, 4)
                            .confirmationDialog(l, isPresented: $frage) { Button("Senden") { Task { await u.aktion() } }; Button("Abbrechen", role: .cancel) {} }
                    }
                }
                if let l = u.lage { LageAnsicht(l: l) }
                if let m = u.meldung { Text(m).font(.footnote).foregroundColor(m.hasPrefix("✓") ? .green : .red) }
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
        .task { await u.lageLaden() }
    }
}

struct LageAnsicht: View {
    let l: [String: Any]
    func n(_ k: String) -> Int { (l[k] as? Int) ?? Int((l[k] as? Double) ?? 0) }
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text((l["co"] as? String) ?? "Lage").font(.headline)
            HStack { kachel("🚍", n("fz")); kachel("⏱", n("spaet")); kachel("🔴", n("stark")) }
            HStack { kachel("↪︎", n("umleit")); kachel("🚨", n("notruf")) }
            ForEach(Array(((l["top"] as? [[String: Any]]) ?? []).prefix(5).enumerated()), id: \.offset) { _, x in
                HStack { Text(x["l"] as? String ?? "").bold(); Text(x["z"] as? String ?? "").lineLimit(1).font(.caption); Spacer(); Text("+\(((x["dl"] as? Int) ?? 0) / 60)").foregroundColor(.orange) }.font(.system(size: 13))
            }
        }
    }
    func kachel(_ s: String, _ v: Int) -> some View { VStack { Text(s); Text("\(v)").font(.system(size: 16, weight: .bold)) }.frame(maxWidth: .infinity).padding(4).background(RoundedRectangle(cornerRadius: 6).fill(Color.white.opacity(0.1))) }
}

#if ZUBW
let LEER = "Sobald du in der Zub-App auf dem iPhone angemeldet bist und ein Zug fährt, siehst du hier den nächsten Halt – als SC mit Abfahrauftrag."
#elseif LAGEW
let LEER = "In der Leitstellen-App auf dem iPhone: Werkzeuge → „iPhone-Widget Lage“ → Verbinden."
#else
let LEER = "Starte in der Fahrgastinfo auf dem iPhone den Reisebegleiter – dann siehst du hier deinen Ausstieg mit Countdown."
#endif

@main
struct ITCSUhr: App {
    var body: some Scene { WindowGroup { UhrStand() } }
}
