import SwiftUI
import MapKit

// 1021 Leitstelle / 1054 Fahrgastinfo: Karte nativ mit Apple-Karten statt Webseite – flüssig auch mit vielen Fahrzeugen,
// 3D-Gebäude, Fußweg zur Haltestelle über Apple Karten. Daten: api.php?a=lskarte (Leitstelle, mit Anmeldung) bzw. a=fkarte (öffentlich).
struct NFzg: Codable, Identifiable, Hashable {
    let l: String; let c: String; let z: String; let n: String; let am: Bool?; let dl: Int?; let la: Double; let lo: Double; let h: Int?; let v: Double?; let k: String?; let b: String; let i: Int; let co: String?
    var nr: String? = nil; var kurs: String? = nil; var on: Bool? = nil; var fahrer: String? = nil; var con: String? = nil
    var id: String { (co ?? "") + "|" + (nr ?? (b + ":" + String(i))) }
    var pos: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: la, longitude: lo) }
}
struct NAntwort: Codable { let t: Double; let fz: [NFzg]; let st: [[NWert]]? }
enum NWert: Codable, Hashable { case s(String), d(Double)
    init(from d: Decoder) throws { let c = try d.singleValueContainer(); if let x = try? c.decode(Double.self) { self = .d(x) } else { self = .s((try? c.decode(String.self)) ?? "") } }
    func encode(to e: Encoder) throws { var c = e.singleValueContainer(); switch self { case .s(let x): try c.encode(x); case .d(let x): try c.encode(x) } }
    var text: String { if case .s(let x) = self { return x }; return "" }; var zahl: Double { if case .d(let x) = self { return x }; return 0 }
}
struct NHalt: Identifiable, Hashable { let name: String; let pos: CLLocationCoordinate2D; var id: String { name }
    static func == (a: NHalt, b: NHalt) -> Bool { a.name == b.name }; func hash(into h: inout Hasher) { h.combine(name) } }

final class NKarteModel: ObservableObject {
    enum Art { case leitstelle, fas }
    let art: Art; let api: URL; var token: String
    @Published var fz: [NFzg] = []
    @Published var halte: [NHalt] = []
    @Published var fehler: String? = nil
    @Published var stand: Date? = nil
    private var lauf: Task<Void, Never>? = nil
    init(art: Art, api: URL, token: String = "") { self.art = art; self.api = api; self.token = token }
    func start() {
        lauf?.cancel()
        lauf = Task { [weak self] in
            var mitHalten = true
            while !Task.isCancelled { guard let self else { return }
                await self.laden(halte: mitHalten); mitHalten = false
                let pause: UInt64 = self.art == .leitstelle ? 3 : 8
                try? await Task.sleep(nanoseconds: pause * 1_000_000_000) }
        }
    }
    func stop() { lauf?.cancel(); lauf = nil }
    @MainActor func setze(_ a: NAntwort) {
        fz = a.fz; stand = Date(timeIntervalSince1970: a.t / 1000); fehler = nil
        if let st = a.st { halte = st.compactMap { x in x.count >= 3 ? NHalt(name: x[0].text, pos: CLLocationCoordinate2D(latitude: x[1].zahl, longitude: x[2].zahl)) : nil } }
    }
    func laden(halte: Bool) async {
        guard var c = URLComponents(url: api, resolvingAgainstBaseURL: false) else { return }
        c.queryItems = [URLQueryItem(name: "a", value: art == .leitstelle ? "lskarte" : "fkarte")] + (halte ? [URLQueryItem(name: "st", value: "1")] : [])
        guard let u = c.url else { return }
        var r = URLRequest(url: u, timeoutInterval: 10); r.cachePolicy = .reloadIgnoringLocalCacheData
        if !token.isEmpty { r.setValue(token, forHTTPHeaderField: "X-Token") }
        guard let (d, resp) = try? await URLSession.shared.data(for: r) else { await MainActor.run { self.fehler = "Keine Verbindung" }; return }
        if let h = resp as? HTTPURLResponse, h.statusCode >= 400 {
            let m = ((try? JSONSerialization.jsonObject(with: d)) as? [String: Any])?["error"] as? String
            await MainActor.run { self.fehler = m ?? "Fehler \(h.statusCode)" }; return }
        if let a = try? JSONDecoder().decode(NAntwort.self, from: d) { await setze(a) }
    }
}

func nFarbe(_ hex: String) -> Color {
    var s = hex.trimmingCharacters(in: .whitespaces); if s.hasPrefix("#") { s.removeFirst() }; if s.count == 3 { s = s.map { "\($0)\($0)" }.joined() }
    let v = UInt64(s, radix: 16) ?? 0x64748b
    return Color(red: Double((v >> 16) & 0xff) / 255, green: Double((v >> 8) & 0xff) / 255, blue: Double(v & 0xff) / 255)
}
func nVersp(_ dl: Int?) -> (String, Color) {
    guard let dl else { return ("", .gray) }
    if dl >= 300 { return ("+\(dl / 60)", Color(red: 0.95, green: 0.25, blue: 0.25)) }
    if dl >= 180 { return ("+\(dl / 60)", .orange) }
    if dl <= -60 { return ("\(dl / 60)", .blue) }
    return ("", Color(red: 0.2, green: 0.75, blue: 0.4))
}

struct NativKarte: View {
    @ObservedObject var m: NKarteModel
    var schliessen: () -> Void
    var oeffneWeb: (String) -> Void = { _ in }   // FAS: „#/fahrt/…“ oder „#/tafel?halt=…“ in der Webansicht öffnen
    @State private var wahl: NFzg? = nil
    @State private var halt: NHalt? = nil
    @State private var suche = ""
    @State private var dreiD = false

    var gefiltert: [NFzg] {
        let q = suche.trimmingCharacters(in: .whitespaces).lowercased(); if q.isEmpty { return m.fz }
        return m.fz.filter { ($0.l + " " + $0.z + " " + ($0.nr ?? "") + " " + ($0.kurs ?? "") + " " + ($0.con ?? "")).lowercased().contains(q) }
    }

    var body: some View {
        if #available(iOS 17.0, *) { karte } else {
            VStack(spacing: 14) { Text("Die native Karte braucht iOS 17 oder neuer.").font(.headline); Button("Schließen", action: schliessen).buttonStyle(.borderedProminent) }.padding(30)
        }
    }

    @available(iOS 17.0, *)
    var karte: some View {
        ZStack(alignment: .top) {
            Map(initialPosition: .automatic) {
                if m.art == .fas || suche.isEmpty {
                    ForEach(m.halte) { h in
                        Annotation(h.name, coordinate: h.pos, anchor: .center) {
                            Circle().fill(Color.white).frame(width: 9, height: 9).overlay(Circle().stroke(Color(red: 0.1, green: 0.35, blue: 0.2), lineWidth: 2))
                                .onTapGesture { halt = h; wahl = nil }
                        }.annotationTitles(.hidden)
                    }
                }
                ForEach(gefiltert) { f in
                    Annotation(f.l, coordinate: f.pos, anchor: .center) {
                        let (t, col) = nVersp(f.dl)
                        HStack(spacing: 2) {
                            Text(f.l.isEmpty ? (f.nr ?? "•") : f.l).font(.system(size: 11, weight: .heavy)).foregroundColor(.white).lineLimit(1)
                            if !t.isEmpty { Text(t).font(.system(size: 9, weight: .bold)).foregroundColor(.white).padding(.horizontal, 3).background(Capsule().fill(col)) }
                        }
                        .padding(.horizontal, 5).padding(.vertical, 3)
                        .background(RoundedRectangle(cornerRadius: 6).fill(nFarbe(f.c)).shadow(radius: 2))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(f.on == false ? Color.gray : Color.white, lineWidth: 1.5))
                        .opacity(f.on == false ? 0.55 : 1)
                        .onTapGesture { wahl = f; halt = nil }
                    }.annotationTitles(.hidden)
                }
                UserAnnotation()
            }
            .mapStyle(.standard(elevation: dreiD ? .realistic : .flat, pointsOfInterest: .excludingAll))
            .mapControls { MapUserLocationButton(); MapCompass(); MapScaleView(); MapPitchToggle() }
            .animation(.linear(duration: m.art == .leitstelle ? 2.8 : 7.5), value: m.fz)   // Fahrzeuge gleiten zwischen den Abfragen

            HStack(spacing: 8) {
                Button(action: schliessen) { Image(systemName: "xmark").font(.system(size: 15, weight: .bold)).frame(width: 34, height: 34).background(Circle().fill(.regularMaterial)) }
                HStack { Image(systemName: "magnifyingglass").foregroundColor(.secondary); TextField(m.art == .leitstelle ? "Fahrzeug, Linie, Kurs …" : "Linie oder Ziel", text: $suche).textInputAutocapitalization(.never) }
                    .padding(.horizontal, 10).frame(height: 34).background(RoundedRectangle(cornerRadius: 10).fill(.regularMaterial))
                Button { dreiD.toggle() } label: { Text(dreiD ? "2D" : "3D").font(.system(size: 13, weight: .bold)).frame(width: 38, height: 34).background(RoundedRectangle(cornerRadius: 10).fill(.regularMaterial)) }
            }.padding(.horizontal, 10).padding(.top, 8)

            VStack { Spacer()
                if let f = wahl { fzgKarte(f) } else if let h = halt { haltKarte(h) }
                else { HStack { Text("\(gefiltert.count) Fahrzeuge").font(.caption.bold()); if let e = m.fehler { Text("· " + e).font(.caption).foregroundColor(.red).lineLimit(1) }; Spacer(); if let s = m.stand { Text(s, style: .time).font(.caption2).foregroundColor(.secondary) } }
                    .padding(.horizontal, 12).padding(.vertical, 8).background(RoundedRectangle(cornerRadius: 12).fill(.regularMaterial)).padding(10) }
            }
        }
        .onAppear { m.start() }
        .onDisappear { m.stop() }
    }

    func fzgKarte(_ f: NFzg) -> some View {
        let akt = m.fz.first(where: { $0.id == f.id }) ?? f, (t, col) = nVersp(akt.dl)
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text(akt.l.isEmpty ? "–" : akt.l).font(.system(size: 15, weight: .heavy)).foregroundColor(.white).padding(.horizontal, 8).padding(.vertical, 3).background(RoundedRectangle(cornerRadius: 6).fill(nFarbe(akt.c)))
                Text(akt.z).font(.headline).lineLimit(1); Spacer()
                Text(t.isEmpty ? (akt.dl == nil ? "" : "pünktlich") : t + " Min").font(.subheadline.bold()).foregroundColor(col)
                Button { wahl = nil } label: { Image(systemName: "xmark.circle.fill").foregroundColor(.secondary) }
            }
            Text((akt.am == true ? "Am Halt: " : "Nächster Halt: ") + (akt.n.isEmpty ? "–" : akt.n)).font(.subheadline)
            if m.art == .leitstelle {
                Text(["Fzg " + (akt.nr ?? ""), akt.kurs.map { "Kurs " + $0 } ?? "", akt.con ?? "", akt.fahrer ?? "", akt.v.map { String(format: "%.0f km/h", $0 * 3.6) } ?? "", akt.on == false ? "offline" : ""].filter { !$0.isEmpty }.joined(separator: " · ")).font(.caption).foregroundColor(.secondary)
            } else if !akt.b.isEmpty {
                Button { oeffneWeb("#/fahrt/" + kodiert(akt.b) + "/" + String(akt.i)) } label: { Label("Fahrtverlauf", systemImage: "list.bullet").frame(maxWidth: .infinity) }.buttonStyle(.borderedProminent)
            }
        }.padding(12).background(RoundedRectangle(cornerRadius: 14).fill(.regularMaterial)).padding(10)
    }

    func haltKarte(_ h: NHalt) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack { Text("H").font(.system(size: 12, weight: .black)).frame(width: 22, height: 22).background(Circle().fill(Color.yellow)); Text(h.name).font(.headline).lineLimit(1); Spacer(); Button { halt = nil } label: { Image(systemName: "xmark.circle.fill").foregroundColor(.secondary) } }
            HStack(spacing: 8) {
                if m.art == .fas { Button { oeffneWeb("#/tafel?halt=" + kodiert(h.name)) } label: { Label("Abfahrten", systemImage: "clock").frame(maxWidth: .infinity) }.buttonStyle(.borderedProminent) }
                Button {   // Fußweg mit Apple Karten
                    let ziel = MKMapItem(placemark: MKPlacemark(coordinate: h.pos)); ziel.name = h.name
                    ziel.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking])
                } label: { Label("Fußweg", systemImage: "figure.walk").frame(maxWidth: .infinity) }.buttonStyle(.bordered)
            }
        }.padding(12).background(RoundedRectangle(cornerRadius: 14).fill(.regularMaterial)).padding(10)
    }
}
