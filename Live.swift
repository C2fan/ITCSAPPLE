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
        let inhalt = ActivityContent(state: st, staleDate: art == "zub" ? Date().addingTimeInterval(3 * 60) : art == "terminal" ? nil : st.zeit.addingTimeInterval(20 * 60))   // Zub: ohne App-Nachricht nach 3 Min. „nicht mehr aktuell“
        if let a = Activity<ITCSLiveAttribute>.activities.first(where: { $0.attributes.art == art }) {
            Task { await a.update(inhalt) }; if art == "zub" || art == "reise" { tokenBeobachten(a) }
        } else if ActivityAuthorizationInfo().areActivitiesEnabled {
            // 875 Zub: mit Push-Schlüssel – der Server hält die Anzeige dann aktuell, auch wenn die App zu ist
            // Reisebegleiter ebenfalls mit Push-Schlüssel: der Server schickt neue Verspätungen, auch wenn die FAS-App zu ist
            let mitPush = art == "zub" || art == "reise"
            let a = (mitPush ? try? Activity.request(attributes: ITCSLiveAttribute(art: art, titel: text(j["titel"])), content: inhalt, pushType: .token) : nil)
                ?? (try? Activity.request(attributes: ITCSLiveAttribute(art: art, titel: text(j["titel"])), content: inhalt, pushType: nil))
            if let a, mitPush { tokenBeobachten(a) }
        }
    }
}

// =====================================================================  1023 Lage der Leitstelle als Live-Aktivität (Push vom Server)
// Nutzt die Verbindung des Lage-Widgets (Werkzeuge → „iPhone-Widget Lage“). Der Server schickt jede Änderung (Notruf, Sprechwunsch,
// Verspätungen) direkt auf den Sperrbildschirm – auch wenn die App zu ist.
@available(iOS 16.2, *)
enum LageLA {
    struct V: Codable { let k: String; let api: String }
    static var verbindung: V? { Ablage.lesen("lageW").flatMap { try? JSONDecoder().decode(V.self, from: $0) } }
    static var laeuft: Bool { Activity<ITCSLiveAttribute>.activities.contains { $0.attributes.art == "lage" } }
    static func melden(_ body: [String: Any]) async -> (String?, ITCSLiveAttribute.ContentState?) {
        guard let v = verbindung, var u = URLComponents(string: v.api) else { return ("Erst in der Leitstelle: Werkzeuge → „iPhone-Widget Lage“ → Verbinden", nil) }
        u.queryItems = [URLQueryItem(name: "a", value: "lagewla")]
        guard let url = u.url else { return ("Adresse fehlt", nil) }
        var r = URLRequest(url: url, timeoutInterval: 15); r.httpMethod = "POST"; r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        var b = body; b["k"] = v.k; b["bundle"] = Bundle.main.bundleIdentifier ?? ""; r.httpBody = try? JSONSerialization.data(withJSONObject: b)
        guard let (d, resp) = try? await URLSession.shared.data(for: r) else { return ("Keine Verbindung zum Server", nil) }
        let j = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any]
        if (resp as? HTTPURLResponse)?.statusCode ?? 0 >= 400 { return ((j?["error"] as? String) ?? "Fehler", nil) }
        guard let st = j?["state"], JSONSerialization.isValidJSONObject(st), let sd = try? JSONSerialization.data(withJSONObject: st) else { return (nil, nil) }
        return (nil, try? JSONDecoder().decode(ITCSLiveAttribute.ContentState.self, from: sd))
    }
    static func starten() async -> String? {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return "Live-Aktivitäten sind in den iPhone-Einstellungen für diese App ausgeschaltet" }
        let (f, st0) = await melden([:]); if let f { return f }
        let st = st0 ?? ITCSLiveAttribute.ContentState(linie: "…", farbe: "#1e6fd8", ziel: "Lage", halt: "wird geladen", zeit: Date(), dl: 0, info: "")
        let inhalt = ActivityContent(state: st, staleDate: Date().addingTimeInterval(1800))
        if let a = Activity<ITCSLiveAttribute>.activities.first(where: { $0.attributes.art == "lage" }) { await a.update(inhalt); beobachten(a); return nil }
        guard let a = try? Activity.request(attributes: ITCSLiveAttribute(art: "lage", titel: "Lage"), content: inhalt, pushType: .token) else { return "Anzeige konnte nicht gestartet werden" }
        beobachten(a); return nil
    }
    static func beobachten(_ a: Activity<ITCSLiveAttribute>) {
        func reg(_ d: Data) { let hex = d.map { String(format: "%02x", $0) }.joined()
            Task { let (_, st) = await melden(["tok": hex]); if let st { await a.update(ActivityContent(state: st, staleDate: Date().addingTimeInterval(1800))) } } }
        if let d = a.pushToken { reg(d) }
        guard !LiveAkt.beobachtet.contains(a.id) else { return }; LiveAkt.beobachtet.insert(a.id)
        Task { for await d in a.pushTokenUpdates { reg(d) } }
    }
    static func beenden() async {
        _ = await melden(["weg": true])
        for a in Activity<ITCSLiveAttribute>.activities where a.attributes.art == "lage" { await a.end(nil, dismissalPolicy: .immediate) }
    }
    static func auffrischen() { Task { for a in Activity<ITCSLiveAttribute>.activities where a.attributes.art == "lage" { beobachten(a); if let d = a.pushToken { let hex = d.map { String(format: "%02x", $0) }.joined(); _ = await melden(["tok": hex]) } } } }   // Server-Anmeldung gilt 24 h
}

// =====================================================================  1081 Einsatztag auf dem Sperrbildschirm (Mitglieder-App)
// Beim Öffnen der App: hat das Mitglied heute einen zugesagten Einsatz, erscheinen Treffpunkt, Uhrzeit (Countdown) und Posten.
@available(iOS 16.2, *)
enum EinsatzLA {
    struct V: Codable { let k: String; let api: String }
    struct E: Codable { let datum: String; let titel: String; let posten: String; let st: String; let treff: String?; let zeit: String? }
    struct D: Codable { let einsatz: E?; let la: Bool? }
    static func pruefen() {
        Task {
            guard let raw = Ablage.lesen("vereinW"), let v = try? JSONDecoder().decode(V.self, from: raw), var u = URLComponents(string: v.api) else { return }
            u.queryItems = [URLQueryItem(name: "a", value: "vwidget"), URLQueryItem(name: "k", value: v.k)]
            guard let url = u.url, let (d, _) = try? await URLSession.shared.data(for: URLRequest(url: url, timeoutInterval: 12)), let j = try? JSONDecoder().decode(D.self, from: d) else { return }
            let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.locale = Locale(identifier: "de_DE")
            let alt = Activity<ITCSLiveAttribute>.activities.filter { $0.attributes.art == "verein" }
            guard j.la == true, let e = j.einsatz, e.datum == f.string(from: Date()), e.st == "zugesagt" || e.st == "bestaetigt" else {
                for a in alt { await a.end(nil, dismissalPolicy: .immediate) }; return }
            var zeit = Calendar.current.startOfDay(for: Date()).addingTimeInterval(23 * 3600)
            if let z = e.zeit, let m = z.range(of: "^\\d{1,2}:\\d{2}$", options: .regularExpression).map({ String(z[$0]) }) {
                let p = m.split(separator: ":").compactMap { Int($0) }; if p.count == 2 { zeit = Calendar.current.startOfDay(for: Date()).addingTimeInterval(Double(p[0] * 3600 + p[1] * 60)) } }
            if Date() > zeit.addingTimeInterval(14 * 3600) { for a in alt { await a.end(nil, dismissalPolicy: .immediate) }; return }
            let st = ITCSLiveAttribute.ContentState(linie: "🚂", farbe: "#8b0a1c", ziel: e.titel, halt: e.treff ?? "", zeit: zeit, dl: 0, info: "Dein Posten: " + e.posten)
            let inhalt = ActivityContent(state: st, staleDate: Calendar.current.startOfDay(for: Date()).addingTimeInterval(24 * 3600))
            if let a = alt.first { await a.update(inhalt) }
            else if ActivityAuthorizationInfo().areActivitiesEnabled { _ = try? Activity.request(attributes: ITCSLiveAttribute(art: "verein", titel: e.titel), content: inhalt, pushType: nil) }
        }
    }
}
