import WidgetKit
import SwiftUI

// Countdown bis zur Zeit – danach läuft er weiter hoch (rot mit „+“), statt bei 0:00 stehen zu bleiben
func wTimer(_ z: Date) -> Text {
    z > Date() ? Text(z, style: .timer) : (Text("+") + Text(z, style: .timer)).foregroundColor(Color(red: 1, green: 0.42, blue: 0.42))
}
import AppIntents
import ActivityKit

// Widget-Erweiterung (ab iOS 17). Welche Widgets eine App bekommt, steuert der Schalter im Projekt:
//   FASW    → App „Fahrgastinfo“: Abfahrten (861: jede Haltestelle einzeln, Linien/Richtung filterbar) + Live-Aktivität Reisebegleiter (858)
//   LAGEW   → App „Leitstelle“: Lage auf einen Blick (862)
//   NURLIVE → Fahrerterminal-Apps: nur Live-Aktivität (859)

let W_GROUP = "group.de.ibiscontroll.itcs"
let W_BG = Color(red: 0.06, green: 0.09, blue: 0.16)

extension Color {
    init(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespaces); if s.hasPrefix("#") { s.removeFirst() }
        if s.count == 3 { s = s.map { "\($0)\($0)" }.joined() }
        let v = UInt64(s, radix: 16) ?? 0x666666
        self.init(red: Double((v >> 16) & 0xff) / 255, green: Double((v >> 8) & 0xff) / 255, blue: Double(v & 0xff) / 255)
    }
}

struct WLinie: View {
    let n: String; let col: String; var gross: CGFloat = 12
    var body: some View {
        Text(n).font(.system(size: gross, weight: .heavy)).foregroundColor(.white).lineLimit(1).minimumScaleFactor(0.6)
            .padding(.horizontal, 5).frame(minWidth: gross * 2.8, minHeight: gross * 1.65).background(RoundedRectangle(cornerRadius: 5).fill(Color(hex: col)))
    }
}

func wUhr(_ z: Date) -> String { let f = DateFormatter(); f.dateFormat = "HH:mm"; return f.string(from: z) }
func wMin(_ z: Date, _ ab: Date) -> String {
    let m = Int((z.timeIntervalSince(ab) / 60).rounded())
    if m <= 0 { return "jetzt" }
    return m < 60 ? "\(m) Min" : wUhr(z)
}
func wVerspaetung(_ dl: Int) -> Color { dl >= 180 ? Color(red: 1, green: 0.45, blue: 0.4) : Color(red: 0.35, green: 0.9, blue: 0.5) }

// =====================================================================================================  Abfahrten (Fahrgastinfo)
#if FASW
struct WDep: Codable { let b: String; let i: Int; let k: Int; let n: String; let col: String?; let d: String?; let p: Double; let r: Double? }
struct WDaten: Codable { let halt: String; let halts: [String]?; let stops: [String: [WDep]]?; let deps: [WDep]?; let c: String; let api: String; let v: String?; let t: Double
    func deps(fuer h: String?) -> (String, [WDep]) {
        if let h = h, let d = stops?[h] { return (h, d) }
        let erst = halts?.first ?? halt
        return (erst, stops?[erst] ?? deps ?? [])
    }
}
struct WRt: Codable { let b: String; let i: Int; let dl: Int?; let nx: Int?; let skip: [Int]? }
struct WLive: Codable { let v: String?; let rt: [WRt]; let cx: [String]? }
struct WZeile: Hashable { let n: String; let col: String; let d: String; let zeit: Date; let live: Bool; let dl: Int }
struct WEintrag: TimelineEntry { let date: Date; let halt: String; let zeilen: [WZeile]; let hinweis: String?; var key = ""; var richtung: String? = nil; var mehrHalte = false; var mehrRicht = false }

func wLaden() -> WDaten? {
    guard let d = Ablage.lesen("fasWidget") else { return nil }
    return try? JSONDecoder().decode(WDaten.self, from: d)
}

func wLive(_ w: WDaten) async -> WLive? {
    guard var u = URLComponents(string: w.api) else { return nil }
    u.queryItems = [URLQueryItem(name: "a", value: "wrt"), URLQueryItem(name: "c", value: w.c)]
    guard let url = u.url else { return nil }
    var r = URLRequest(url: url); r.timeoutInterval = 8; r.cachePolicy = .reloadIgnoringLocalCacheData
    guard let (d, _) = try? await URLSession.shared.data(for: r) else { return nil }
    return try? JSONDecoder().decode(WLive.self, from: d)
}

// Haltestellen, die in der App „Zu meinen iPhone-Widgets“ hinzugefügt wurden
struct HaltEintrag: AppEntity {
    let id: String
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Haltestelle"
    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(id)") }
    static var defaultQuery = HaltSuche()
}
struct HaltSuche: EntityQuery {
    func alle() -> [HaltEintrag] { let w = wLaden(); return (w?.halts ?? (w.map { [$0.halt] } ?? [])).filter { !$0.isEmpty }.map { HaltEintrag(id: $0) } }
    func entities(for identifiers: [String]) async throws -> [HaltEintrag] { identifiers.map { HaltEintrag(id: $0) } }
    func suggestedEntities() async throws -> [HaltEintrag] { alle() }
    func defaultResult() async -> HaltEintrag? { alle().first }
}
struct HaltWahl: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Haltestelle"
    static var description = IntentDescription("Welche Haltestelle dieses Widget zeigt. Haltestellen fügst du in der App unter „Widget“ hinzu.")
    @Parameter(title: "Haltestelle") var halt: HaltEintrag?
    @Parameter(title: "Nur Linien", description: "z. B. 302 308 – leer = alle") var linien: String?
    @Parameter(title: "Nur Richtung", description: "Teil des Ziels, z. B. Hattingen – leer = alle") var richtung: String?
}

// 1055 Im Widget umschalten (ohne App): ▶ nächste Haltestelle, ⇄ Richtung – Auswahl je Widget-Einstellung in der Erweiterung gemerkt
struct WUmschalten: AppIntent {
    static var title: LocalizedStringResource = "Abfahrten umschalten"
    static var isDiscoverable = false
    @Parameter(title: "Widget") var key: String
    @Parameter(title: "Was") var was: String
    init() {}
    init(key: String, was: String) { self.key = key; self.was = was }
    func perform() async throws -> some IntentResult {
        let d = UserDefaults.standard
        if was == "ri" { d.set(d.integer(forKey: "wri|" + key) + 1, forKey: "wri|" + key) }
        else { d.set(d.integer(forKey: "wh|" + key) + 1, forKey: "wh|" + key); d.set(0, forKey: "wri|" + key) }
        return .result()
    }
}
func wAuswahl(_ c: HaltWahl, _ w: WDaten) -> (key: String, halt: String?, mehrHalte: Bool) {
    let key = [c.halt?.id ?? "", c.linien ?? "", c.richtung ?? ""].joined(separator: "|")
    let hs = (w.halts ?? [w.halt]).filter { !$0.isEmpty }
    guard hs.count > 1 else { return (key, c.halt?.id, false) }
    let basis = hs.firstIndex(of: c.halt?.id ?? "") ?? 0, n = UserDefaults.standard.integer(forKey: "wh|" + key)
    return (key, hs[((basis + n) % hs.count + hs.count) % hs.count], true)
}
func wRichtungen(_ deps: [WDep], linien: Set<String>) -> [String] {
    var r: [String] = []; for x in deps { if !linien.isEmpty && !linien.contains(x.n.lowercased()) { continue }; let d = x.d ?? ""; if !d.isEmpty && !r.contains(d) { r.append(d) } }; return Array(r.prefix(6))
}

func wZeilen(_ deps: [WDep], _ w: WDaten, _ live: WLive?, ab: Date, linien: Set<String>, richtung: String) -> [WZeile] {
    var rt: [String: WRt] = [:]; for x in live?.rt ?? [] { rt["\(x.b):\(x.i)"] = x }
    let cx = Set(live?.cx ?? []), alt = Date().timeIntervalSince1970 * 1000 - w.t > 20 * 60 * 1000
    var out: [WZeile] = []
    for x in deps {
        if !linien.isEmpty && !linien.contains(x.n.lowercased()) { continue }
        if richtung.hasPrefix("=") { if (x.d ?? "").lowercased() != String(richtung.dropFirst()) { continue } }
        else if !richtung.isEmpty && !(x.d ?? "").lowercased().contains(richtung) { continue }
        let gk = "\(x.b):\(x.i)"; if cx.contains(gk) { continue }
        var ms = x.p, lv = false, dl = 0
        if let r = rt[gk] {
            if let nx = r.nx, nx > x.k { continue }
            if let s = r.skip, s.contains(x.k) { continue }
            if let d = r.dl { dl = max(0, d); ms = x.p + Double(dl) * 1000; lv = true }
        } else if !alt, let rr = x.r { ms = rr; lv = rr != x.p; dl = Int((rr - x.p) / 1000) }
        let z = Date(timeIntervalSince1970: ms / 1000)
        if z < ab.addingTimeInterval(-30) { continue }
        out.append(WZeile(n: x.n, col: x.col ?? "#666666", d: x.d ?? "", zeit: z, live: lv, dl: dl))
    }
    return out.sorted { $0.zeit < $1.zeit }
}

struct WProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> WEintrag {
        WEintrag(date: Date(), halt: "Bochum Hbf", zeilen: [
            WZeile(n: "302", col: "#e2001a", d: "Gelsenkirchen Buer", zeit: Date().addingTimeInterval(120), live: true, dl: 0),
            WZeile(n: "308", col: "#009640", d: "Hattingen Mitte", zeit: Date().addingTimeInterval(420), live: false, dl: 0),
            WZeile(n: "318", col: "#009640", d: "Bochum-Dahlhausen", zeit: Date().addingTimeInterval(780), live: true, dl: 60)], hinweis: nil)
    }
    func filter(_ c: HaltWahl) -> (Set<String>, String) {
        let l = Set((c.linien ?? "").lowercased().split(whereSeparator: { $0 == " " || $0 == "," || $0 == ";" }).map(String.init))
        return (l, (c.richtung ?? "").trimmingCharacters(in: .whitespaces).lowercased())
    }
    // 1055: gewählte Haltestelle/Richtung aus dem Umschalten im Widget
    func wahl(_ c: HaltWahl, _ w: WDaten) -> (String, [WDep], Set<String>, String, String, String?, Bool, Bool) {
        let a = wAuswahl(c, w), (h, d) = w.deps(fuer: a.halt), (l, r0) = filter(c)
        var r = r0, rl: String? = nil, mehrR = false
        if r0.isEmpty { let R = wRichtungen(d, linien: l); if R.count > 1 { mehrR = true; let i = UserDefaults.standard.integer(forKey: "wri|" + a.key) % (R.count + 1); if i > 0 { rl = R[i - 1]; r = "=" + R[i - 1].lowercased() } } }
        return (h, d, l, r, a.key, rl, a.mehrHalte, mehrR)
    }
    func snapshot(for c: HaltWahl, in context: Context) async -> WEintrag {
        guard let w = wLaden() else { return placeholder(in: context) }
        let (h, d, l, r, k, rl, mh, mr) = wahl(c, w)
        var live: WLive? = nil; if !context.isPreview { live = await wLive(w) }
        return WEintrag(date: Date(), halt: h, zeilen: wZeilen(d, w, live, ab: Date(), linien: l, richtung: r), hinweis: nil, key: k, richtung: rl, mehrHalte: mh, mehrRicht: mr)
    }
    func timeline(for c: HaltWahl, in context: Context) async -> Timeline<WEintrag> {
        let jetzt = Date()
        guard let w = wLaden() else {
            return Timeline(entries: [WEintrag(date: jetzt, halt: "Fahrgastinfo", zeilen: [], hinweis: "In der App eine Haltestelle öffnen → „Widget“ → „Zu meinen iPhone-Widgets“.")], policy: .after(jetzt.addingTimeInterval(30 * 60)))
        }
        let (h, d, l, r, k, rl, mh, mr) = wahl(c, w), live = await wLive(w)
        var hinweis: String? = nil
        let vA = (live?.v ?? "").split(separator: ".").first.map(String.init) ?? "", vB = (w.v ?? "").split(separator: ".").first.map(String.init) ?? ""
        if !vA.isEmpty && !vB.isEmpty && vA != vB { hinweis = "Fahrplan geändert – App kurz öffnen" }
        let min0 = Date(timeIntervalSince1970: floor(jetzt.timeIntervalSince1970 / 60) * 60)
        var entries: [WEintrag] = []
        for m in 0..<30 {
            let t = min0.addingTimeInterval(Double(m) * 60), z = wZeilen(d, w, live, ab: t, linien: l, richtung: r)
            var hh = hinweis; if z.isEmpty && hh == nil { hh = jetzt.timeIntervalSince1970 * 1000 - w.t > 8 * 3600 * 1000 ? "App kurz öffnen zum Aktualisieren" : "Zurzeit keine Abfahrt" }
            entries.append(WEintrag(date: t, halt: h, zeilen: z, hinweis: hh, key: k, richtung: rl, mehrHalte: mh, mehrRicht: mr))
        }
        return Timeline(entries: entries, policy: .after(jetzt.addingTimeInterval(10 * 60)))
    }
}

func wHaltURL(_ halt: String) -> URL? {
    var u = URLComponents(); u.scheme = "de.ibiscontroll.itcs.fas"; u.host = "halt"; u.queryItems = [URLQueryItem(name: "halt", value: halt)]; return u.url
}

struct WAnsicht: View {
    @Environment(\.widgetFamily) var fam
    @Environment(\.showsWidgetContainerBackground) var mitHintergrund   // false = StandBy (iPhone quer am Ladekabel)
    let e: WEintrag
    var anzahl: Int { switch fam { case .systemSmall: return 3; case .systemMedium: return 4; case .systemLarge, .systemExtraLarge: return 9; default: return 2 } }
    var body: some View { inhalt.widgetURL(wHaltURL(e.halt)).containerBackground(W_BG, for: .widget) }
    @ViewBuilder var inhalt: some View {
        if fam == .accessoryRectangular { klein } else if fam == .accessoryInline { zeile } else if fam == .systemSmall && !mitHintergrund { standby } else { gross }
    }
    var gross: some View {
        VStack(alignment: .leading, spacing: fam == .systemSmall ? 5 : 6) {
            HStack(spacing: 6) {
                Text("H").font(.system(size: 11, weight: .black)).foregroundColor(Color(red: 0.06, green: 0.3, blue: 0.1))
                    .frame(width: 18, height: 18).background(Circle().fill(Color(red: 1, green: 0.84, blue: 0)))
                Text(e.halt).font(.system(size: 13, weight: .bold)).foregroundColor(.white).lineLimit(1)
                Spacer(minLength: 0)
                if e.mehrRicht {   // 1055 Richtung umschalten
                    Button(intent: WUmschalten(key: e.key, was: "ri")) {
                        Text(e.richtung.map { "→ " + $0 } ?? "⇄ alle").font(.system(size: 10, weight: .semibold)).lineLimit(1).frame(maxWidth: fam == .systemSmall ? 52 : 120)
                            .padding(.horizontal, 6).padding(.vertical, 3).background(Capsule().fill(Color.white.opacity(0.15)))
                    }.buttonStyle(.plain).foregroundColor(.white)
                }
                if e.mehrHalte {   // 1055 nächste Haltestelle
                    Button(intent: WUmschalten(key: e.key, was: "h")) {
                        Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold)).frame(width: 22, height: 20).background(Capsule().fill(Color.white.opacity(0.15)))
                    }.buttonStyle(.plain).foregroundColor(.white)
                }
            }
            if e.zeilen.isEmpty {
                Spacer(minLength: 0)
                Text(e.hinweis ?? "Zurzeit keine Abfahrt").font(.caption).foregroundColor(.white.opacity(0.7))
                Spacer(minLength: 0)
            } else {
                ForEach(Array(e.zeilen.prefix(anzahl).enumerated()), id: \.offset) { _, z in
                    HStack(spacing: 6) {
                        WLinie(n: z.n, col: z.col)
                        if fam != .systemSmall { Text(z.d).font(.system(size: 13)).foregroundColor(.white).lineLimit(1) }
                        Spacer(minLength: 2)
                        Text(wMin(z.zeit, e.date)).font(.system(size: 13, weight: .semibold)).monospacedDigit().foregroundColor(z.live ? wVerspaetung(z.dl) : .white)
                    }
                    if fam == .systemSmall { Text(z.d).font(.system(size: 10)).foregroundColor(.white.opacity(0.75)).lineLimit(1).padding(.top, -3) }
                }
                Spacer(minLength: 0)
                if let h = e.hinweis { Text(h).font(.system(size: 9)).foregroundColor(.orange).lineLimit(1) }
            }
        }
    }
    // 1287 StandBy: nächste Abfahrt riesig (aus der Ferne lesbar), darunter die beiden folgenden
    var standby: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(e.halt).font(.system(size: 14, weight: .bold)).foregroundColor(.white.opacity(0.75)).lineLimit(1)
            if let z = e.zeilen.first {
                HStack(spacing: 6) { WLinie(n: z.n, col: z.col, gross: 18); Text(z.d).font(.system(size: 14, weight: .semibold)).foregroundColor(.white).lineLimit(1) }
                Text(wMin(z.zeit, e.date)).font(.system(size: 46, weight: .heavy)).monospacedDigit().foregroundColor(z.live ? wVerspaetung(z.dl) : .white).minimumScaleFactor(0.6).lineLimit(1)
                ForEach(Array(e.zeilen.dropFirst().prefix(2).enumerated()), id: \.offset) { _, n in
                    HStack(spacing: 4) { Text(n.n).font(.system(size: 13, weight: .heavy)).foregroundColor(Color(hex: n.col)); Spacer(minLength: 2); Text(wMin(n.zeit, e.date)).font(.system(size: 13, weight: .semibold)).monospacedDigit().foregroundColor(.white.opacity(0.85)) }
                }
            } else { Text(e.hinweis ?? "Keine Abfahrt").font(.system(size: 16)).foregroundColor(.white.opacity(0.8)) }
        }
    }
    var klein: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(e.halt).font(.system(size: 12, weight: .bold)).lineLimit(1)
            ForEach(Array(e.zeilen.prefix(2).enumerated()), id: \.offset) { _, z in
                HStack(spacing: 4) { Text(z.n).font(.system(size: 12, weight: .heavy)); Text(z.d).font(.system(size: 12)).lineLimit(1); Spacer(minLength: 2); Text(wMin(z.zeit, e.date)).font(.system(size: 12, weight: .semibold)) }
            }
            if e.zeilen.isEmpty { Text(e.hinweis ?? "Keine Abfahrt").font(.system(size: 11)) }
        }
    }
    var zeile: some View {
        Group { if let z = e.zeilen.first { Text("\(z.n) \(z.d) · \(wMin(z.zeit, e.date))") } else { Text(e.halt) } }
    }
}

struct AbfahrtenWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "FASAbfahrten", intent: HaltWahl.self, provider: WProvider()) { e in WAnsicht(e: e) }
            .configurationDisplayName("Abfahrten")
            .description("Nächste Abfahrten einer Haltestelle – live mit Verspätung. Lange drücken → „Widget bearbeiten“ für Haltestelle, Linien, Richtung.")
            .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular, .accessoryInline])
    }
}
#endif

// =====================================================================================================  Lage (Leitstelle)
#if LAGEW
struct LTop: Codable, Hashable { let nr: String; let l: String; let c: String?; let z: String?; let dl: Int }
struct LDaten: Codable { let co: String?; let fz: Int; let spaet: Int; let stark: Int; let umleit: Int; let notruf: Int; let top: [LTop] }
struct LEintrag: TimelineEntry { let date: Date; let d: LDaten?; let fehler: String? }
struct LVerbindung: Codable { let k: String; let c: String; let api: String; let co: String? }

struct LProvider: TimelineProvider {
    func placeholder(in context: Context) -> LEintrag {
        LEintrag(date: Date(), d: LDaten(co: "Bogestra", fz: 42, spaet: 5, stark: 2, umleit: 3, notruf: 0, top: [LTop(nr: "30207", l: "302", c: "#e2001a", z: "Buer", dl: 420)]), fehler: nil)
    }
    func getSnapshot(in context: Context, completion: @escaping (LEintrag) -> Void) {
        if context.isPreview { return completion(placeholder(in: context)) }
        Task { completion(await laden()) }
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<LEintrag>) -> Void) {
        Task { let e = await laden(); completion(Timeline(entries: [e], policy: .after(Date().addingTimeInterval(5 * 60)))) }
    }
    func laden() async -> LEintrag {
        guard let raw = Ablage.lesen("lageW"), let v = try? JSONDecoder().decode(LVerbindung.self, from: raw) else {
            return LEintrag(date: Date(), d: nil, fehler: "In der Leitstellen-App: Werkzeuge → „iPhone-Widget Lage“ → Verbinden")
        }
        guard var u = URLComponents(string: v.api) else { return LEintrag(date: Date(), d: nil, fehler: "Adresse fehlt") }
        u.queryItems = [URLQueryItem(name: "a", value: "lagew"), URLQueryItem(name: "k", value: v.k)]
        guard let url = u.url else { return LEintrag(date: Date(), d: nil, fehler: "Adresse fehlt") }
        var r = URLRequest(url: url); r.timeoutInterval = 10; r.cachePolicy = .reloadIgnoringLocalCacheData
        guard let (d, resp) = try? await URLSession.shared.data(for: r) else { return LEintrag(date: Date(), d: nil, fehler: "Keine Verbindung") }
        if let h = resp as? HTTPURLResponse, h.statusCode >= 400 {
            let msg = (try? JSONSerialization.jsonObject(with: d) as? [String: Any])?["error"] as? String
            return LEintrag(date: Date(), d: nil, fehler: msg ?? "Fehler \(h.statusCode)")
        }
        return LEintrag(date: Date(), d: try? JSONDecoder().decode(LDaten.self, from: d), fehler: nil)
    }
}

struct LKachel: View {
    let wert: Int; let text: String; let farbe: Color
    var body: some View {
        VStack(spacing: 0) {
            Text("\(wert)").font(.system(size: 22, weight: .heavy)).monospacedDigit().foregroundColor(farbe).minimumScaleFactor(0.6)
            Text(text).font(.system(size: 9, weight: .semibold)).foregroundColor(.white.opacity(0.75)).lineLimit(1).minimumScaleFactor(0.7)
        }.frame(maxWidth: .infinity).padding(.vertical, 4).background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.07)))
    }
}

struct LAnsicht: View {
    @Environment(\.widgetFamily) var fam
    let e: LEintrag
    var body: some View { inhalt.containerBackground(W_BG, for: .widget) }
    @ViewBuilder var inhalt: some View {
        if let d = e.d {
            if fam == .accessoryRectangular {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Lage \(d.co ?? "")").font(.system(size: 12, weight: .bold)).lineLimit(1)
                    Text("🚍 \(d.fz)  ⏱ \(d.spaet)  ⚠ \(d.umleit)" + (d.notruf > 0 ? "  🚨 \(d.notruf)" : "")).font(.system(size: 12))
                }
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    HStack { Text("🖥 Lage").font(.system(size: 13, weight: .bold)).foregroundColor(.white); Text(d.co ?? "").font(.system(size: 11)).foregroundColor(.white.opacity(0.6)).lineLimit(1); Spacer(); Text(wUhr(e.date)).font(.system(size: 10)).foregroundColor(.white.opacity(0.5)) }
                    if d.notruf > 0 { Text("🚨 \(d.notruf) offener Notruf").font(.system(size: 12, weight: .heavy)).foregroundColor(.white).padding(.horizontal, 6).padding(.vertical, 2).background(RoundedRectangle(cornerRadius: 5).fill(Color.red)) }
                    HStack(spacing: 5) {
                        LKachel(wert: d.fz, text: "Fahrzeuge", farbe: .white)
                        LKachel(wert: d.spaet, text: "≥ 3 Min", farbe: d.spaet > 0 ? .orange : .white)
                        if fam != .systemSmall { LKachel(wert: d.stark, text: "≥ 5 Min", farbe: d.stark > 0 ? Color(red: 1, green: 0.45, blue: 0.4) : .white) }
                        LKachel(wert: d.umleit, text: "Umleit./Bau", farbe: d.umleit > 0 ? .yellow : .white)
                    }
                    if fam != .systemSmall {
                        ForEach(Array(d.top.prefix(fam == .systemLarge ? 6 : 2).enumerated()), id: \.offset) { _, t in
                            HStack(spacing: 6) { WLinie(n: t.l.isEmpty ? "?" : t.l, col: t.c ?? "#666666", gross: 11); Text("Kurs \(t.nr)").font(.system(size: 12)).foregroundColor(.white); Text(t.z ?? "").font(.system(size: 11)).foregroundColor(.white.opacity(0.6)).lineLimit(1); Spacer(); Text("+\(t.dl / 60)").font(.system(size: 12, weight: .bold)).foregroundColor(wVerspaetung(t.dl)) }
                        }
                    }
                    Spacer(minLength: 0)
                }
            }
        } else {
            Text(e.fehler ?? "Keine Daten").font(.caption).foregroundColor(.white.opacity(0.8))
        }
    }
}

struct LageWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ITCSLage", provider: LProvider()) { e in LAnsicht(e: e) }
            .configurationDisplayName("Lage")
            .description("Verspätete Kurse, Umleitungen, angemeldete Fahrzeuge und Notrufe.")
            .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular])
    }
}
#endif

// =====================================================================================================  943/965 Widget „Verein“ (Mitglieder-App)
#if VEREINW
struct VEinsatz: Codable { let datum: String; let titel: String; let posten: String; let st: String; let treff: String?; var zeit: String? = nil; var fid: String? = nil }
struct VHeute: Codable { let titel: String; let treff: String? }
struct VAnfrage: Codable { let fid: String; let f: String; let datum: String; let titel: String; let posten: String }
struct VDaten: Codable { let name: String?; let einsatz: VEinsatz?; let offen: Int; let heute: VHeute?; var anfrage: VAnfrage? = nil }

// 1075 Einsatzanfrage direkt im Widget zu-/absagen
struct VAntwort: AppIntent {
    static var title: LocalizedStringResource = "Einsatz zu-/absagen"
    static var isDiscoverable = false
    @Parameter(title: "Fahrt") var fid: String
    @Parameter(title: "Posten") var f: String
    @Parameter(title: "Wahl") var wahl: String
    init() {}
    init(fid: String, f: String, wahl: String) { self.fid = fid; self.f = f; self.wahl = wahl }
    func perform() async throws -> some IntentResult {
        guard let raw = Ablage.lesen("vereinW"), let v = try? JSONDecoder().decode(VVerbindung.self, from: raw), var u = URLComponents(string: v.api) else { return .result() }
        u.queryItems = [URLQueryItem(name: "a", value: "vwidgetantwort")]
        guard let url = u.url else { return .result() }
        var r = URLRequest(url: url, timeoutInterval: 15); r.httpMethod = "POST"; r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.httpBody = try? JSONSerialization.data(withJSONObject: ["k": v.k, "fid": fid, "f": f, "wahl": wahl])
        _ = try? await URLSession.shared.data(for: r)
        return .result()   // danach zeichnet iOS das Widget neu (holt den neuen Stand)
    }
}
struct VEintrag: TimelineEntry { let date: Date; let d: VDaten?; let fehler: String? }
struct VVerbindung: Codable { let k: String; let api: String }

struct VProvider: TimelineProvider {
    func placeholder(in context: Context) -> VEintrag { VEintrag(date: Date(), d: VDaten(name: "Max", einsatz: VEinsatz(datum: "2026-12-27", titel: "Nikolausfahrt", posten: "Zugbegleiter", st: "zugesagt", treff: "8:30 Wuppertal Hbf"), offen: 1, heute: nil), fehler: nil) }
    func getSnapshot(in context: Context, completion: @escaping (VEintrag) -> Void) { if context.isPreview { return completion(placeholder(in: context)) }; Task { completion(await laden()) } }
    func getTimeline(in context: Context, completion: @escaping (Timeline<VEintrag>) -> Void) { Task { let e = await laden(); completion(Timeline(entries: [e], policy: .after(Date().addingTimeInterval(30 * 60)))) } }
    func laden() async -> VEintrag {
        guard let raw = Ablage.lesen("vereinW"), let v = try? JSONDecoder().decode(VVerbindung.self, from: raw), var u = URLComponents(string: v.api) else {
            return VEintrag(date: Date(), d: nil, fehler: "In der Mitglieder-App: Mein Ausweis → „iPhone-Widget verbinden“") }
        u.queryItems = [URLQueryItem(name: "a", value: "vwidget"), URLQueryItem(name: "k", value: v.k)]
        guard let url = u.url else { return VEintrag(date: Date(), d: nil, fehler: "Adresse fehlt") }
        var r = URLRequest(url: url); r.timeoutInterval = 10; r.cachePolicy = .reloadIgnoringLocalCacheData
        guard let res = try? await URLSession.shared.data(for: r) else { return VEintrag(date: Date(), d: nil, fehler: "Keine Verbindung") }
        if let h = res.1 as? HTTPURLResponse, h.statusCode >= 400 { return VEintrag(date: Date(), d: nil, fehler: ((try? JSONSerialization.jsonObject(with: res.0)) as? [String: Any])?["error"] as? String ?? "Fehler \(h.statusCode)") }
        return VEintrag(date: Date(), d: try? JSONDecoder().decode(VDaten.self, from: res.0), fehler: nil)
    }
}
func vDatum(_ iso: String) -> String {
    let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; guard let d = f.date(from: iso) else { return iso }
    if Calendar.current.isDateInToday(d) { return "Heute" }; if Calendar.current.isDateInTomorrow(d) { return "Morgen" }
    let g = DateFormatter(); g.locale = Locale(identifier: "de_DE"); g.dateFormat = "EE, d. MMM"; return g.string(from: d)
}
struct VAnsicht: View {
    @Environment(\.widgetFamily) var fam
    let e: VEintrag
    var body: some View { inhalt.containerBackground(Color(red: 0.55, green: 0.04, blue: 0.11), for: .widget) }
    @ViewBuilder var inhalt: some View {
        if let d = e.d {
            if fam == .accessoryRectangular {
                VStack(alignment: .leading, spacing: 1) {
                    Text(d.einsatz.map { "🚂 " + vDatum($0.datum) } ?? "🚂 Kein Einsatz").font(.system(size: 13, weight: .bold))
                    Text(d.einsatz.map { $0.posten + " · " + $0.titel } ?? "Verein").font(.system(size: 12)).lineLimit(1)
                    if d.offen > 0 { Text("✋ \(d.offen) Anfrage(n) offen").font(.system(size: 11)) }
                }
            } else if fam == .accessoryInline {
                Text(d.einsatz.map { "🚂 " + vDatum($0.datum) + " · " + $0.posten } ?? (d.offen > 0 ? "✋ \(d.offen) Anfragen" : "🚂 Kein Einsatz"))
            } else {
                VStack(alignment: .leading, spacing: 5) {
                    HStack { Text("🚂 Verein").font(.system(size: 13, weight: .bold)); Spacer(); if d.offen > 0 { Text("✋ \(d.offen)").font(.system(size: 12, weight: .heavy)).padding(.horizontal, 6).padding(.vertical, 1).background(Capsule().fill(Color.orange)) } }
                    if let h = d.heute { Text("Heute: " + h.titel).font(.system(size: 11, weight: .semibold)).lineLimit(1).opacity(0.9) }
                    if let a = d.anfrage, fam != .systemSmall || d.einsatz?.st == "angefragt" {   // 1075 offene Anfrage mit Knöpfen
                        Text("✋ " + a.posten + " · " + vDatum(a.datum)).font(.system(size: 13, weight: .bold)).lineLimit(1)
                        Text(a.titel).font(.system(size: 11)).lineLimit(1).opacity(0.85)
                        HStack(spacing: 6) {
                            Button(intent: VAntwort(fid: a.fid, f: a.f, wahl: "zusage")) { Text("✅ Zusagen").font(.system(size: 12, weight: .bold)).frame(maxWidth: .infinity).padding(.vertical, 5).background(RoundedRectangle(cornerRadius: 8).fill(Color.green.opacity(0.85))) }.buttonStyle(.plain)
                            Button(intent: VAntwort(fid: a.fid, f: a.f, wahl: "absage")) { Text("❌ Absagen").font(.system(size: 12, weight: .bold)).frame(maxWidth: .infinity).padding(.vertical, 5).background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.2))) }.buttonStyle(.plain)
                        }
                    } else if let x = d.einsatz {
                        Text(vDatum(x.datum)).font(.system(size: 20, weight: .heavy))
                        Text(x.posten + (x.st == "angefragt" ? " (Anfrage)" : "")).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                        Text(x.titel).font(.system(size: 12)).lineLimit(fam == .systemSmall ? 1 : 2).opacity(0.85)
                        if fam != .systemSmall, let t = x.treff, !t.isEmpty { Text("📍 " + t).font(.system(size: 11)).lineLimit(1).opacity(0.8) }
                    } else { Text("Kein Einsatz geplant").font(.system(size: 14, weight: .semibold)) }
                    Spacer(minLength: 0)
                }.foregroundColor(.white)
            }
        } else { Text(e.fehler ?? "Keine Daten").font(.caption).foregroundColor(.white.opacity(0.85)) }
    }
}
struct VereinWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ITCSVerein", provider: VProvider()) { e in VAnsicht(e: e) }
            .configurationDisplayName("Verein")
            .description("Dein nächster Einsatz, offene Anfragen und die Fahrt heute.")
            .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
    }
}
#endif

// =====================================================================================================  938 Widget „Dienstplan“ (Terminal-Apps)
#if NURLIVE && !ZUBW
struct DDienst: Codable { let datum: String; let kurs: String; let beginn: String; let ende: String; let linie: String; let farbe: String; let ab: String; let fahrten: Int }
struct DDaten: Codable { let name: String?; let dienste: [DDienst] }
struct DEintrag: TimelineEntry { let date: Date; let d: DDaten?; let fehler: String? }
struct DProvider: TimelineProvider {
    func placeholder(in context: Context) -> DEintrag { DEintrag(date: Date(), d: DDaten(name: "Max", dienste: [DDienst(datum: "2026-12-21", kurs: "Kurs 30207", beginn: "5:12", ende: "13:40", linie: "308", farbe: "#1e6fd8", ab: "Betriebshof Engelsburg", fahrten: 14)]), fehler: nil) }
    func getSnapshot(in context: Context, completion: @escaping (DEintrag) -> Void) { if context.isPreview { return completion(placeholder(in: context)) }; Task { completion(await laden()) } }
    func getTimeline(in context: Context, completion: @escaping (Timeline<DEintrag>) -> Void) { Task { let e = await laden(); completion(Timeline(entries: [e], policy: .after(Date().addingTimeInterval(30 * 60)))) } }
    func laden() async -> DEintrag {
        guard let raw = Ablage.lesen("dienstW"), let v = try? JSONDecoder().decode(VVerbindungD.self, from: raw), var u = URLComponents(string: v.api) else {
            return DEintrag(date: Date(), d: nil, fehler: "Im Terminal: Einstellungen → „Dienstplan-Widget verbinden“") }
        u.queryItems = [URLQueryItem(name: "a", value: "dienstw"), URLQueryItem(name: "k", value: v.k)]
        guard let url = u.url else { return DEintrag(date: Date(), d: nil, fehler: "Adresse fehlt") }
        var r = URLRequest(url: url); r.timeoutInterval = 10; r.cachePolicy = .reloadIgnoringLocalCacheData
        guard let res = try? await URLSession.shared.data(for: r) else { return DEintrag(date: Date(), d: nil, fehler: "Keine Verbindung") }
        if let h = res.1 as? HTTPURLResponse, h.statusCode >= 400 { return DEintrag(date: Date(), d: nil, fehler: ((try? JSONSerialization.jsonObject(with: res.0)) as? [String: Any])?["error"] as? String ?? "Fehler \(h.statusCode)") }
        return DEintrag(date: Date(), d: try? JSONDecoder().decode(DDaten.self, from: res.0), fehler: nil)
    }
}
struct VVerbindungD: Codable { let k: String; let api: String }
func dTag(_ iso: String) -> String {
    let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; guard let d = f.date(from: iso) else { return iso }
    if Calendar.current.isDateInToday(d) { return "Heute" }; if Calendar.current.isDateInTomorrow(d) { return "Morgen" }
    let g = DateFormatter(); g.locale = Locale(identifier: "de_DE"); g.dateFormat = "EE, d. MMM"; return g.string(from: d)
}
struct DAnsicht: View {
    @Environment(\.widgetFamily) var fam
    let e: DEintrag
    var body: some View { inhalt.containerBackground(W_BG, for: .widget) }
    @ViewBuilder var inhalt: some View {
        if let d = e.d {
            let n = d.dienste.first
            if fam == .accessoryRectangular {
                VStack(alignment: .leading, spacing: 1) {
                    Text(n.map { "🚌 " + dTag($0.datum) + " " + $0.beginn } ?? "🚌 Kein Dienst").font(.system(size: 13, weight: .bold))
                    Text(n.map { $0.kurs + ($0.linie.isEmpty ? "" : " · Linie " + $0.linie) } ?? "Dienstplan").font(.system(size: 12)).lineLimit(1)
                    if let a = n?.ab, !a.isEmpty { Text("📍 " + a).font(.system(size: 11)).lineLimit(1) }
                }
            } else if fam == .accessoryInline {
                Text(n.map { "🚌 " + dTag($0.datum) + " " + $0.beginn + " · " + $0.kurs } ?? "🚌 Kein Dienst")
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    Text("🚌 Mein Dienst").font(.system(size: 12, weight: .bold)).opacity(0.8)
                    if let x = n {
                        Text(dTag(x.datum) + " · " + x.beginn).font(.system(size: 20, weight: .heavy))
                        HStack(spacing: 6) { if !x.linie.isEmpty { WLinie(n: x.linie, col: x.farbe, gross: 13) }; Text(x.kurs).font(.system(size: 13, weight: .semibold)).lineLimit(1) }
                        if !x.ab.isEmpty { Text("📍 " + x.ab).font(.system(size: 11)).lineLimit(1).opacity(0.85) }
                        if fam != .systemSmall { Text("bis ca. \(x.ende) · \(x.fahrten) Fahrten").font(.system(size: 11)).opacity(0.7) }
                        if fam == .systemLarge || fam == .systemMedium { ForEach(Array(d.dienste.dropFirst().prefix(fam == .systemLarge ? 3 : 1).enumerated()), id: \.offset) { _, y in
                            Text(dTag(y.datum) + " " + y.beginn + " · " + y.kurs).font(.system(size: 11)).lineLimit(1).opacity(0.75) } }
                    } else { Text("Kein Dienst geplant").font(.system(size: 14, weight: .semibold)) }
                    Spacer(minLength: 0)
                }.foregroundColor(.white)
            }
        } else { Text(e.fehler ?? "Keine Daten").font(.caption).foregroundColor(.white.opacity(0.85)) }
    }
}
struct DienstWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ITCSDienst", provider: DProvider()) { e in DAnsicht(e: e) }
            .configurationDisplayName("Dienstplan")
            .description("Dein nächster Dienst mit Uhrzeit, Kurs, Linie und Ort.")
            .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular, .accessoryInline])
    }
}
#endif

// =====================================================================================================  Live-Aktivität (Reisebegleiter / Fahrerterminal)
#if FASW || NURLIVE || LAGEW || VEREINW
struct LiveWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ITCSLiveAttribute.self) { ctx in
            LiveSperr(a: ctx.attributes, s: ctx.state, alt: ctx.isStale).padding(12).activityBackgroundTint(W_BG).activitySystemActionForegroundColor(.white)
        } dynamicIsland: { ctx in
            let s = ctx.state, reise = ctx.attributes.art == "reise", art = ctx.attributes.art
            if art == "lage" {   // 1023 Lage der Leitstelle
                return DynamicIsland {
                    DynamicIslandExpandedRegion(.leading) { WLinie(n: s.linie, col: s.farbe, gross: 14).padding(.leading, 4) }
                    DynamicIslandExpandedRegion(.center) { Text(s.ziel).font(.system(size: 14, weight: .semibold)).lineLimit(1) }
                    DynamicIslandExpandedRegion(.bottom) { VStack(alignment: .leading, spacing: 2) { Text(s.halt).font(.system(size: 13, weight: .bold)).lineLimit(1); Text(s.info).font(.system(size: 11)).opacity(0.75).lineLimit(1) }.frame(maxWidth: .infinity, alignment: .leading) }
                } compactLeading: { Text("🖥").font(.system(size: 13)) } compactTrailing: { Text(s.linie).font(.system(size: 12, weight: .heavy)).foregroundColor(Color(hex: s.farbe)).lineLimit(1) } minimal: { Text(s.linie).font(.system(size: 10, weight: .heavy)).foregroundColor(Color(hex: s.farbe)).lineLimit(1) }
            }
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { WLinie(n: s.linie, col: s.farbe, gross: 14).padding(.leading, 4) }
                DynamicIslandExpandedRegion(.trailing) { wTimer(s.zeit).font(.system(size: 18, weight: .bold)).monospacedDigit().frame(maxWidth: 80).multilineTextAlignment(.trailing) }
                DynamicIslandExpandedRegion(.center) { Text(s.ziel).font(.system(size: 14, weight: .semibold)).lineLimit(1) }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack { Text((reise ? "Ausstieg: " : "Nächster Halt: ") + s.halt).font(.system(size: 13)).lineLimit(1); Spacer()
                        if s.dl >= 60 { Text("+\(s.dl / 60) Min").font(.system(size: 13, weight: .bold)).foregroundColor(wVerspaetung(s.dl)) } }
                }
            } compactLeading: {
                Text(s.linie).font(.system(size: 13, weight: .heavy)).foregroundColor(Color(hex: s.farbe))
            } compactTrailing: {
                wTimer(s.zeit).monospacedDigit().frame(maxWidth: 52)
            } minimal: {
                Text(s.linie).font(.system(size: 11, weight: .heavy)).foregroundColor(Color(hex: s.farbe))
            }
        }
    }
}

struct LiveSperr: View {
    let a: ITCSLiveAttribute; let s: ITCSLiveAttribute.ContentState; var alt = false
    var body: some View {
        if a.art == "lage" { lage } else if a.art == "verein" { verein } else { normal }
    }
    var lage: some View {   // 1023 Lage der Leitstelle auf dem Sperrbildschirm
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 8) { WLinie(n: s.linie, col: s.farbe, gross: 15); Text(s.ziel).font(.system(size: 15, weight: .semibold)).foregroundColor(.white).lineLimit(1); Spacer(); Text(wUhr(s.zeit)).font(.system(size: 11)).foregroundColor(.white.opacity(0.5)) }
            Text(s.halt).font(.system(size: 16, weight: .bold)).foregroundColor(.white).lineLimit(1)
            Text(alt ? "⚠︎ Nicht mehr aktuell – Leitstellen-App öffnen" : s.info).font(.system(size: 11, weight: alt ? .semibold : .regular)).foregroundColor(alt ? .orange : .white.opacity(0.65)).lineLimit(1)
        }
    }
    var verein: some View {   // 1081 Einsatztag (Mitglieder-App)
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 8) { Text("🚂").font(.system(size: 18)); Text(s.ziel).font(.system(size: 15, weight: .semibold)).foregroundColor(.white).lineLimit(1); Spacer()
                if s.zeit > Date() { Text(timerInterval: Date()...s.zeit, countsDown: true).font(.system(size: 18, weight: .heavy)).monospacedDigit().foregroundColor(.white).multilineTextAlignment(.trailing).frame(maxWidth: 90) } }
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 1) { Text("Treffpunkt").font(.system(size: 11)).foregroundColor(.white.opacity(0.6)); Text(s.halt.isEmpty ? "–" : s.halt).font(.system(size: 15, weight: .bold)).foregroundColor(.white).lineLimit(2) }
                Spacer()
                VStack(alignment: .trailing, spacing: 1) { Text("Uhrzeit").font(.system(size: 11)).foregroundColor(.white.opacity(0.6)); Text(wUhr(s.zeit)).font(.system(size: 15, weight: .bold)).foregroundColor(.white) }
            }
            Text(s.info).font(.system(size: 12, weight: .semibold)).foregroundColor(Color(red: 1, green: 0.8, blue: 0.4)).lineLimit(1)
        }
    }
    var normal: some View {
        let reise = a.art == "reise"
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                WLinie(n: s.linie, col: s.farbe, gross: 15)
                Text(s.ziel).font(.system(size: 15, weight: .semibold)).foregroundColor(.white).lineLimit(1)
                Spacer()
                if s.dl >= 60 { Text("+\(s.dl / 60) Min").font(.system(size: 14, weight: .bold)).foregroundColor(wVerspaetung(s.dl)) }
                else { Text("pünktlich").font(.system(size: 12)).foregroundColor(wVerspaetung(0)) }
            }
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(reise ? "Ausstieg" : "Nächster Halt").font(.system(size: 11)).foregroundColor(.white.opacity(0.6))
                    Text(s.halt).font(.system(size: 16, weight: .bold)).foregroundColor(.white).lineLimit(1)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 1) {
                    Text(wUhr(s.zeit)).font(.system(size: 11)).foregroundColor(.white.opacity(0.6))
                    wTimer(s.zeit).font(.system(size: 22, weight: .heavy)).monospacedDigit().foregroundColor(.white).multilineTextAlignment(.trailing)
                }
            }
            if alt { Text("⚠︎ Nicht mehr aktuell – App öffnen").font(.system(size: 11, weight: .semibold)).foregroundColor(.orange).lineLimit(1) }
            else if !s.info.isEmpty { Text(s.info).font(.system(size: 11)).foregroundColor(.white.opacity(0.6)).lineLimit(1) }
            #if ZUBW
            if #available(iOS 17.0, *), !alt, let l = s.zp9, let u = s.zp9Url, let t = s.zp9Tok, let b = s.zp9Body {   // 903 Zp 9 direkt vom Sperrbildschirm
                Button(intent: Zp9Intent(url: u, tok: t, body: b)) { Label(l, systemImage: "flag.checkered").font(.system(size: 14, weight: .bold)).frame(maxWidth: .infinity) }
                    .buttonStyle(.borderedProminent).tint(.green)
            }
            #endif
        }
    }
}
#endif

// =====================================================================================================  877/940 Kontrollzentrum & Action-Taste (ab iOS 18)
// Terminal: „Sprechwunsch“ · Zub-App: „Abfahrauftrag (Zp 9)“. Öffnet die App und führt die Aktion dort aus (Zp 9 wird in der App noch per Wischen bestätigt).
#if NURLIVE || ZUBW
@available(iOSApplicationExtension 18.0, *)
struct AktionControl: ControlWidget {
    static var appId: String { (Bundle.main.bundleIdentifier ?? "").replacingOccurrences(of: ".widget", with: "") }
    #if ZUBW
    static let k = "zp9", titel = "Abfahrauftrag", icon = "flag.checkered", info = "Öffnet die Zub-App mit dem Abfahrauftrag (Zp 9) für den aktuellen Halt."
    #else
    static let k = "sprechwunsch", titel = "Sprechwunsch", icon = "phone.bubble.fill", info = "Schickt einen Sprechwunsch an die Leitstelle."
    #endif
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "ITCSAktion") {
            ControlWidgetButton(action: OpenURLIntent(URL(string: AktionControl.appId + "://aktion?k=" + AktionControl.k)!)) { Label(AktionControl.titel, systemImage: AktionControl.icon) }
        }.displayName(LocalizedStringResource(stringLiteral: AktionControl.titel)).description(LocalizedStringResource(stringLiteral: AktionControl.info))
    }
}
#endif

// =====================================================================================================  Bündel je App
@main
struct ITCSWidgets: WidgetBundle {
    var body: some Widget {
        #if FASW
        AbfahrtenWidget()
        LiveWidget()
        #elseif LAGEW
        LageWidget()
        LiveWidget()   // 1023
        #elseif VEREINW
        VereinWidget()
        LiveWidget()   // 1081
        #else
        LiveWidget()
        if #available(iOSApplicationExtension 18.0, *) { AktionControl() }
        #if NURLIVE && !ZUBW
        DienstWidget()
        #endif
        #endif
    }
}
