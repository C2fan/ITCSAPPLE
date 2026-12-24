import SwiftUI
import WebKit
import CoreLocation
import WidgetKit
import PassKit
import AVFoundation
import AVKit

// Terminal wach halten ohne „Jetzt läuft“-Anzeige auf dem Sperrbildschirm: unhörbarer Tiefton (18 Hz, sehr leise) nativ und mit anderer Audio gemischt –
// ein Audio-Element in der Webansicht würde iOS als Mediensteuerung (oben auf dem Sperrbildschirm) anzeigen
enum Wach {
    static var player: AVAudioPlayer?
    static func an() {
        if player?.isPlaying == true { return }
        if player == nil {
            let rate = 8000, n = rate * 2; var d = Data()
            func u32(_ v: UInt32) { var x = v.littleEndian; d.append(Data(bytes: &x, count: 4)) }
            func u16(_ v: UInt16) { var x = v.littleEndian; d.append(Data(bytes: &x, count: 2)) }
            d.append("RIFF".data(using: .ascii)!); u32(UInt32(36 + n * 2)); d.append("WAVEfmt ".data(using: .ascii)!); u32(16); u16(1); u16(1); u32(UInt32(rate)); u32(UInt32(rate * 2)); u16(2); u16(16)
            d.append("data".data(using: .ascii)!); u32(UInt32(n * 2))
            for i in 0..<n { var v = Int16(0.003 * 32767 * sin(2 * Double.pi * 18 * Double(i) / Double(rate))).littleEndian; d.append(Data(bytes: &v, count: 2)) }
            player = try? AVAudioPlayer(data: d); player?.numberOfLoops = -1; player?.volume = 1
        }
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.mixWithOthers, .allowBluetoothA2DP, .allowAirPlay])
        try? AVAudioSession.sharedInstance().setActive(true)
        player?.play()
    }
    static func aus() { player?.stop() }
}

// Töne und Ansagen des Terminals nativ abspielen (mit anderer Audio gemischt → keine Mediensteuerung auf dem Sperrbildschirm); Ende meldet die Seite weiter
final class NatTon: NSObject, AVAudioPlayerDelegate {
    static let shared = NatTon()
    var spieler: [Int: AVAudioPlayer] = [:]
    weak var web: WKWebView?
    func spielen(_ j: [String: Any], web w: WKWebView?) {
        if (j["op"] as? String) == "stop" { for (_, p) in spieler { p.stop() }; spieler.removeAll(); return }
        guard let id = (j["id"] as? NSNumber)?.intValue, let b = j["b64"] as? String, let d = Data(base64Encoded: b) else { return }
        web = w
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.mixWithOthers, .allowBluetoothA2DP, .allowAirPlay])
        try? AVAudioSession.sharedInstance().setActive(true)
        guard let p = try? AVAudioPlayer(data: d) else { ende(id); return }
        p.volume = Float((j["vol"] as? NSNumber)?.doubleValue ?? 1); p.delegate = self; spieler[id] = p
        if !p.play() { spieler[id] = nil; ende(id) }
    }
    func ende(_ id: Int) { DispatchQueue.main.async { self.web?.evaluateJavaScript("window.itcsSndEnde && window.itcsSndEnde(\(id))", completionHandler: nil) } }
    func audioPlayerDidFinishPlaying(_ p: AVAudioPlayer, successfully flag: Bool) {
        guard let id = spieler.first(where: { $0.value === p })?.key else { return }; spieler[id] = nil; ende(id)
    }
}

// Ein Bereich als Vollbild-Webansicht: Standort (ohne ständiges Nachfragen), Mikrofon/Kamera für Funk und Fotos,
// Ansagen ohne Antippen, Bildschirm bleibt an, Dialoge (Bestätigen/Eingabe) wie im Browser.

final class WebModel: ObservableObject {
    @Published var laedt = true
    @Published var fehler: String? = nil
    @Published var erstGeladen = false
    weak var web: WKWebView?
    var aktion: String? = nil   // 877/940 Kontrollzentrum/Action-Taste: Aktion, sobald die Seite geladen ist
    func neuLaden() { fehler = nil; web?.reload() }
    func aktionAusfuehren() {
        guard let k = aktion, erstGeladen, let w = web else { return }; aktion = nil
        let js = "window.ITCS_AKTION_PENDING = '\(k)'; if (window.ITCS_AKTION) { window.ITCS_AKTION_PENDING = null; window.ITCS_AKTION('\(k)'); }"
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { w.evaluateJavaScript(js, completionHandler: nil) }
    }
}

struct WebScreen: View {
    let bereich: Bereich
    var zurueck: (() -> Void)? = nil   // 971: in der App „ITCS“ zurück zur Bereichs-Übersicht
    @StateObject private var model = WebModel()
    @State private var menu = false
    @State private var adrDlg = false
    @State private var adrNeu = ""
    @State private var neuBuild = 0   // 867: neuere Version in TestFlight
    @State private var hinweis: String? = nil   // 1023/1096 kurze Rückmeldung aus dem Menü
    @State private var lageAn = false
    @State private var karte: NKarteModel? = nil   // 1021/1054 native Karte
    @Environment(\.horizontalSizeClass) private var hsc

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            Color(red: 0.06, green: 0.09, blue: 0.16).ignoresSafeArea()
            WebView(bereich: bereich, model: model)
                .opacity(model.erstGeladen ? 1 : 0)
                .padding(.leading, karte != nil && hsc == .regular ? UIScreen.main.bounds.width * 0.55 : 0)   // iPad: Karte links, Leitstelle/FAS rechts
            if let k = karte, hsc == .regular {
                NativKarte(m: k, schliessen: { karte = nil }, oeffneWeb: webHash).frame(width: UIScreen.main.bounds.width * 0.55).frame(maxHeight: .infinity, alignment: .leading).ignoresSafeArea(edges: .bottom)
            }
            if neuBuild > 0 {
                VStack {
                    HStack(spacing: 10) {
                        Image(systemName: "arrow.down.app.fill").font(.system(size: 20))
                        Text("Neue Version in TestFlight").font(.system(size: 14, weight: .semibold))
                        Spacer(minLength: 4)
                        Button("Öffnen") { if let u = URL(string: "itms-beta://") { UIApplication.shared.open(u) } }.font(.system(size: 14, weight: .bold))
                        Button { UserDefaults.standard.set(neuBuild, forKey: "tfWeg"); neuBuild = 0 } label: { Image(systemName: "xmark").font(.system(size: 13, weight: .bold)) }
                    }
                    .foregroundColor(.white).padding(.horizontal, 14).padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Color(red: 0.12, green: 0.43, blue: 0.85)).shadow(radius: 6))
                    .padding(.horizontal, 12).padding(.top, 6)
                    Spacer()
                }.frame(maxWidth: .infinity, maxHeight: .infinity).transition(.move(edge: .top))
            }
            if !model.erstGeladen && model.fehler == nil {   // Startbild statt weißer Seite/Ladebalken
                VStack(spacing: 16) {
                    Image(systemName: bereich.icon).font(.system(size: 64, weight: .semibold)).foregroundColor(.white.opacity(0.9))
                    Text(bereich.name).font(.title2.bold()).foregroundColor(.white)
                    ProgressView().tint(.white)
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            if let f = model.fehler {
                VStack(spacing: 14) {
                    Image(systemName: "wifi.exclamationmark").font(.system(size: 44))
                    Text("Keine Verbindung zum Server").font(.headline)
                    Text(f).font(.caption).foregroundColor(.secondary).multilineTextAlignment(.center)
                    Button("Erneut versuchen") { model.neuLaden() }.buttonStyle(.borderedProminent)
                }
                .padding(30).frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(red: 0.06, green: 0.09, blue: 0.16))
            }
            Button { menu = true } label: {
                Image(systemName: "ellipsis.circle.fill").font(.system(size: 26))
                    .foregroundColor(.white.opacity(0.55)).padding(6)
            }
            .padding(.leading, 4).padding(.bottom, 2)
            .confirmationDialog(bereich.name, isPresented: $menu, titleVisibility: .visible) {
                if let z = zurueck { Button("◀︎ Zur Übersicht (alle Bereiche)") { z() } }
                Button("Neu laden") { model.neuLaden() }
                if MODUS.hasPrefix("t_") || MODUS == "zub" || MODUS == "alle" { Button("🔊 Lautsprecher wählen (Bluetooth/AirPlay)") { Lautsprecher.waehlen() } }   // 1033
                if MODUS == "leitstelle" { if #available(iOS 16.2, *) {   // 1023 Lage in der Dynamic Island / auf dem Sperrbildschirm
                    Button(lageAn ? "🚨 Lage vom Sperrbildschirm nehmen" : "🚨 Lage auf den Sperrbildschirm") {
                        Task { if lageAn { await LageLA.beenden(); lageAn = false; hinweis = "Lage-Anzeige beendet" } else { if let f = await LageLA.starten() { hinweis = f } else { lageAn = true; hinweis = "✓ Lage läuft jetzt auf dem Sperrbildschirm und in der Dynamic Island" } } }
                    }
                } }
                if MODUS == "leitstelle" || MODUS == "fas" { Button(MODUS == "fas" ? "🗺 Karte mit Apple-Karten" : "🗺 Native Karte (Apple-Karten)") { karteOeffnen() } }   // 1021/1054
                if MODUS == "fas" { Button(AutoBegleit.an ? "🚍 Reisebegleiter automatisch: An (ausschalten)" : "🚍 Reisebegleiter automatisch vorschlagen") {   // 1056
                    AutoBegleit.an.toggle(); hinweis = AutoBegleit.an ? "✓ Sitzt du in einem Bus oder einer Bahn, schlägt das iPhone den Reisebegleiter vor. Bitte den Standort auf „Immer“ erlauben." : "Ausgeschaltet" } }
                Button(SSO.an ? "🔑 Eine Anmeldung für alle Apps: An (ausschalten)" : "🔑 Eine Anmeldung für alle ITCS-Apps einschalten") {   // 1096
                    SSO.an.toggle(); hinweis = SSO.an ? "✓ Ab jetzt: einmal anmelden – die anderen ITCS-Apps auf diesem iPhone übernehmen die Anmeldung beim nächsten Öffnen" : "Anmeldungen werden nicht mehr geteilt"; model.neuLaden()
                }
                Button("Zur Startseite des Bereichs") { if let u = URL(string: bereich.url) { model.fehler = nil; model.web?.load(URLRequest(url: u)) } }
                Button("Adresse ändern …") { adrNeu = model.web?.url?.absoluteString ?? bereich.url; adrDlg = true }
                Button("In Safari öffnen") { if let u = model.web?.url ?? URL(string: bereich.url) { UIApplication.shared.open(u) } }
                Button("Abbrechen", role: .cancel) {}
            }
        }
        .alert("Adresse ändern", isPresented: $adrDlg) {
            TextField("https://…", text: $adrNeu).keyboardType(.URL).autocapitalization(.none)
            Button("Speichern") {
                var u = adrNeu.trimmingCharacters(in: .whitespaces); if !u.isEmpty && !u.lowercased().hasPrefix("http") { u = "https://" + u }
                UserDefaults.standard.set(u, forKey: "adresse." + bereich.id)
                if let x = URL(string: u) { model.fehler = nil; model.web?.load(URLRequest(url: x)) }
            }
            Button("Standard wiederherstellen") { UserDefaults.standard.removeObject(forKey: "adresse." + bereich.id); if let x = URL(string: APPS[bereich.id]?.url ?? TERMINALS.first(where: { $0.id == bereich.id })?.url ?? bereich.url) { model.web?.load(URLRequest(url: x)) } }
            Button("Abbrechen", role: .cancel) {}
        } message: { Text("Startadresse dieser App (wird gemerkt).") }
        .fullScreenCover(isPresented: Binding(get: { karte != nil && hsc != .regular }, set: { if !$0 { karte = nil } })) {
            if let k = karte { NativKarte(m: k, schliessen: { karte = nil }, oeffneWeb: { h in karte = nil; webHash(h) }) }
        }
        .alert(hinweis ?? "", isPresented: Binding(get: { hinweis != nil }, set: { if !$0 { hinweis = nil } })) { Button("OK", role: .cancel) {} }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in vordergrund() }
        .onOpenURL { url in   // Tipp auf das iPhone-Widget → Halttafel dieser Haltestelle
            if url.host == "ziel", let q = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "q" })?.value { zielOeffnen(q); return }   // 1064 Teilen-Erweiterung
            if let z = qrZiel(url, basis: bereich.url) { model.fehler = nil; model.web?.load(URLRequest(url: z)); return }   // 974 Einrichten per QR
            if url.host == "aktion", let k = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "k" })?.value, k.range(of: "^[a-z0-9]{1,20}$", options: .regularExpression) != nil {
                model.aktion = k; model.aktionAusfuehren(); return }   // 877/940 Kontrollzentrum / Action-Taste
            guard let h = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "halt" })?.value,
                  let u = URL(string: ohneHash(model.web?.url?.absoluteString ?? bereich.url) + "#/tafel?halt=" + kodiert(h)) else { return }
            model.fehler = nil; model.web?.load(URLRequest(url: u))
        }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true; vordergrund() }
        .task { neuBuild = await tfNeuerBuild() }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }
}

extension WebScreen {
    func vordergrund() {
        if #available(iOS 16.2, *) {
            if MODUS == "mitglieder" || MODUS == "alle" { EinsatzLA.pruefen() }   // 1081
            if MODUS == "leitstelle" { lageAn = LageLA.laeuft; if lageAn { LageLA.auffrischen() } }   // 1023
        }
        if MODUS == "fas" || MODUS == "alle", let d = Ablage.lesen("teilenZiel"), let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
           let q = j["q"] as? String, let t = j["t"] as? Double, Date().timeIntervalSince1970 - t < 600 {   // 1064 falls die Teilen-Erweiterung die App nicht selbst öffnen konnte
            Ablage.setzen(nil, "teilenZiel"); DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { zielOeffnen(q) } }
    }
    func webHash(_ h: String) {   // aus der nativen Karte: Fahrt/Abfahrten in der Webansicht zeigen
        guard let u = URL(string: ohneHash(model.web?.url?.absoluteString ?? bereich.url) + h) else { return }
        model.fehler = nil; model.web?.load(URLRequest(url: u))
    }
    func karteOeffnen() {   // 1021/1054
        let seite = model.web?.url ?? URL(string: bereich.url)
        guard let api = URL(string: "api.php", relativeTo: seite)?.absoluteURL else { return }
        if MODUS == "fas" { karte = NKarteModel(art: .fas, api: api); return }
        model.web?.evaluateJavaScript("(function(){try{return JSON.parse(localStorage.getItem('itcs.ls.sess')||'{}').token||''}catch(e){return ''}})()") { r, _ in
            let t = (r as? String) ?? ""
            if t.isEmpty { hinweis = "Bitte zuerst in der Leitstelle anmelden" } else { karte = NKarteModel(art: .leitstelle, api: api, token: t) }
        }
    }
    func zielOeffnen(_ q: String) {   // 1064 geteilte Adresse/Ort → Verbindung dorthin
        Ablage.setzen(nil, "teilenZiel")
        let basis = ohneHash(model.web?.url?.absoluteString ?? bereich.url)
        guard basis.contains("/ris"), let u = URL(string: basis + "#/ziel?q=" + kodiert(String(q.prefix(500)))) else { return }
        model.fehler = nil; model.web?.load(URLRequest(url: u))
    }
}

// 1096 Eine Anmeldung für alle ITCS-Apps: Anmelde-Schlüssel der Seiten liegen zusätzlich im gemeinsamen Schlüsselbund.
// Öffnet man eine andere ITCS-App, übernimmt sie fehlende Anmeldungen von dort. Schalter im Menü (gilt für alle Apps), Standard aus.
enum SSO {
    static var an: Bool {
        get { Ablage.lesen("ssoAn").map { String(decoding: $0, as: UTF8.self) == "1" } ?? false }
        set { Ablage.setzen(newValue ? Data("1".utf8) : nil, "ssoAn"); if !newValue { Ablage.setzen(nil, "sso") } }
    }
    static var daten: [String: String] { Ablage.lesen("sso").flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: String] } ?? [:] }
    static func merken(_ k: String, _ v: String?) {
        guard an, k.count < 80 else { return }
        var d = daten; if let v, v != "\"\"", !v.isEmpty { d[k] = String(v.prefix(4000)) } else { d.removeValue(forKey: k) }
        if let x = try? JSONSerialization.data(withJSONObject: d) { Ablage.setzen(x, "sso") }
    }
    static var js: String? {
        guard an, let j = try? JSONSerialization.data(withJSONObject: daten), let js = String(data: j, encoding: .utf8) else { return nil }
        return """
        (function(){ var D = \(js), RX = /^(itcs\\.ls\\.sess|itcs\\.t\\.[^.]+\\.(ttoken|tsub)|hsbzub\\.(tok|name|rolle)|hsbVTok|itcs\\.fs\\.[^.]+\\.token)$/;
          try { for (var k in D) { if (!RX.test(k)) continue; var v = localStorage.getItem(k); if (v == null || v === '' || v === '""') localStorage.setItem(k, D[k]); } } catch (e) {}
          var S = Storage.prototype, si = S.setItem, ri = S.removeItem;
          function post(k, v) { try { window.webkit.messageHandlers.itcsSSO.postMessage({ k: k, v: v }); } catch (e) {} }
          S.setItem = function (k, v) { si.apply(this, arguments); try { if (this === window.localStorage && RX.test(String(k))) post(String(k), String(v)); } catch (e) {} };
          S.removeItem = function (k) { ri.apply(this, arguments); try { if (this === window.localStorage && RX.test(String(k))) post(String(k), null); } catch (e) {} };
          try { for (var i = 0; i < localStorage.length; i++) { var kk = localStorage.key(i); if (RX.test(kk) && !(kk in D)) post(kk, localStorage.getItem(kk)); } } catch (e) {}
        })();
        """
    }
}

struct WebView: UIViewRepresentable {
    let bereich: Bereich
    let model: WebModel

    func makeCoordinator() -> Coordinator { Coordinator(bereich: bereich, model: model) }

    func makeUIView(context: Context) -> WKWebView {
        let cfg = WKWebViewConfiguration()
        cfg.allowsInlineMediaPlayback = true
        cfg.mediaTypesRequiringUserActionForPlayback = []          // Ansagen/Gong ohne vorheriges Antippen
        cfg.websiteDataStore = .default()                          // Anmeldung, Einstellungen bleiben gespeichert
        if #available(iOS 14.0, *) { cfg.limitsNavigationsToAppBoundDomains = true }   // nötig, damit iOS Service-Worker erlaubt → läuft auch OFFLINE aus dem Speicher
        cfg.applicationNameForUserAgent = "Version/17.0 Mobile/15E148 Safari/604.1 ITCS-iOS/1.0"
        let uc = WKUserContentController()
        uc.add(context.coordinator, name: "itcsGeo")
        uc.add(context.coordinator, name: "itcsBg")
        if MODUS == "fas" || MODUS == "alle" { uc.add(context.coordinator, name: "itcsWidget") }   // Abfahrten für das iPhone-Widget
        uc.add(context.coordinator, name: "itcsWecker")   // 883 Aussteige-Wecker
        if MODUS == "leitstelle" { uc.add(context.coordinator, name: "itcsLage") }   // 862 Lage-Widget verbinden
        if MODUS == "mitglieder" { uc.add(context.coordinator, name: "itcsVerein") }   // 943/965 Vereins-Widget verbinden
        if MODUS.hasPrefix("t_") || MODUS == "alle" { uc.add(context.coordinator, name: "itcsDienst") }   // 938 Dienstplan-Widget verbinden   // 943/965 Vereins-Widget verbinden
        uc.add(context.coordinator, name: "itcsLive")   // 858/859 Live-Aktivität
        uc.add(context.coordinator, name: "itcsWach")   // Wachhalte-Ton nativ (keine Mediensteuerung auf dem Sperrbildschirm)
        uc.add(context.coordinator, name: "itcsSnd")   // Töne/Ansagen nativ
        uc.add(context.coordinator, name: "itcsRoute")   // 1311 Lautsprecher (Bluetooth/AirPlay) wählen
        uc.add(context.coordinator, name: "itcsSSO")   // 1096 eine Anmeldung für alle Apps
        if let sj = SSO.js { uc.addUserScript(WKUserScript(source: sj, injectionTime: .atDocumentStart, forMainFrameOnly: true)) }
        uc.addUserScript(WKUserScript(source: "window.__itcsNative = true; try { if (navigator.mediaSession) { navigator.mediaSession.metadata = null; navigator.mediaSession.playbackState = 'none'; } } catch(e) {}", injectionTime: .atDocumentStart, forMainFrameOnly: true))
        uc.addUserScript(WKUserScript(source: GEO_SHIM, injectionTime: .atDocumentStart, forMainFrameOnly: false))
        if let pj = pushJS() { uc.addUserScript(WKUserScript(source: pj, injectionTime: .atDocumentEnd, forMainFrameOnly: true)) }   // 874 Push-Token für die Seite
        cfg.userContentController = uc

        let w = WKWebView(frame: .zero, configuration: cfg)
        w.navigationDelegate = context.coordinator
        w.uiDelegate = context.coordinator
        w.allowsBackForwardNavigationGestures = true
        w.isOpaque = false
        w.backgroundColor = UIColor(red: 0.06, green: 0.09, blue: 0.16, alpha: 1)
        w.scrollView.contentInsetAdjustmentBehavior = .never
        if #available(iOS 16.4, *) { w.isInspectable = true }
        context.coordinator.web = w
        model.web = w
        Einst.anwenden(w)   // 956/957 Schriftgröße und Dunkelmodus
        for n in [UIContentSizeCategory.didChangeNotification, UserDefaults.didChangeNotification] {
            NotificationCenter.default.addObserver(forName: n, object: nil, queue: .main) { [weak w] _ in if let w { Einst.anwenden(w) } } }
        if let u = URL(string: bereich.url) { w.load(URLRequest(url: u)) }
        return w
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        coordinator.stopGeo()
        uiView.configuration.userContentController.removeScriptMessageHandler(forName: "itcsGeo")
        uiView.configuration.userContentController.removeScriptMessageHandler(forName: "itcsBg")
        if MODUS == "fas" { uiView.configuration.userContentController.removeScriptMessageHandler(forName: "itcsWidget") }
        if MODUS == "leitstelle" { uiView.configuration.userContentController.removeScriptMessageHandler(forName: "itcsLage") }
        uiView.configuration.userContentController.removeScriptMessageHandler(forName: "itcsLive")
        uiView.configuration.userContentController.removeScriptMessageHandler(forName: "itcsWach"); Wach.aus()
        uiView.configuration.userContentController.removeScriptMessageHandler(forName: "itcsSnd")
        uiView.configuration.userContentController.removeScriptMessageHandler(forName: "itcsRoute")
    }

    // ------------------------------------------------------------------ Coordinator
    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler, CLLocationManagerDelegate {
        let bereich: Bereich
        let model: WebModel
        weak var web: WKWebView?
        let lm = CLLocationManager()
        var watching = false
        // Hintergrund: iOS hält die Webseite an, wenn der Bildschirm aus ist → die App meldet Position und „noch da“ selbst an den Server
        var cfg: [String: Any]? = nil
        var imHintergrund = false
        var lastPos = Date.distantPast, lastPoll = Date.distantPast

        init(bereich: Bereich, model: WebModel) {
            self.bereich = bereich; self.model = model
            super.init()
            NotificationCenter.default.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in self?.imHintergrund = true; self?.lastPoll = .distantPast }
            NotificationCenter.default.addObserver(forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main) { [weak self] _ in self?.imHintergrund = false }
            if #available(iOS 16.2, *) { NotificationCenter.default.addObserver(forName: LiveAkt.tokenNeu, object: nil, queue: .main) { [weak self] n in   // 875
                guard let t = n.userInfo?["tok"] as? String, let art = n.userInfo?["art"] as? String, let b = Bundle.main.bundleIdentifier else { return }
                self?.web?.evaluateJavaScript("window.itcsLiveTok && window.itcsLiveTok('\(t)','\(b)','\(art)')", completionHandler: nil) } }
            NotificationCenter.default.addObserver(forName: PushDelegate.neu, object: nil, queue: .main) { [weak self] _ in if let pj = pushJS() { self?.web?.evaluateJavaScript(pj, completionHandler: nil) } }
            NotificationCenter.default.addObserver(forName: PushDelegate.oeffnen, object: nil, queue: .main) { [weak self] n in   // Tipp auf eine Mitteilung: Adresse (relativ zum Server) öffnen
                guard let s = n.object as? String, let u = URL(string: s.hasPrefix("http") ? s : SERVER + s), u.host == URL(string: SERVER)?.host else { return }
                self?.web?.load(URLRequest(url: u)) }
            lm.delegate = self
            lm.distanceFilter = kCLDistanceFilterNone
            lm.activityType = .automotiveNavigation
            lm.pausesLocationUpdatesAutomatically = false
            // Akku: höchste Navi-Genauigkeit (GPS + Sensoren) nur am Ladekabel, sonst „Best“ (GPS) – spart spürbar Akku, Genauigkeit bleibt für Busse/Bahnen gleich
            UIDevice.current.isBatteryMonitoringEnabled = true
            let genau = { [weak self] in let s = UIDevice.current.batteryState; self?.lm.desiredAccuracy = (s == .charging || s == .full) ? kCLLocationAccuracyBestForNavigation : kCLLocationAccuracyBest }
            genau(); NotificationCenter.default.addObserver(forName: UIDevice.batteryStateDidChangeNotification, object: nil, queue: .main) { _ in genau() }
        }

        // --- Standort: die Seite ruft navigator.geolocation auf → hier nativ erfüllt (nur einmal fragen)
        func userContentController(_ uc: WKUserContentController, didReceive message: WKScriptMessage) {
            if message.name == "itcsWidget" { widgetSpeichern(message.body); return }
            if message.name == "itcsWecker" { if let j = message.body as? [String: Any] { weckerStellen(j) }; return }
            if message.name == "itcsLage" { lageSpeichern(message.body); return }
            if message.name == "itcsDienst" { if JSONSerialization.isValidJSONObject(message.body), let d = try? JSONSerialization.data(withJSONObject: message.body) { Ablage.setzen(d, "dienstW"); WidgetCenter.shared.reloadAllTimelines() }; return }
            if message.name == "itcsVerein" { if JSONSerialization.isValidJSONObject(message.body), let d = try? JSONSerialization.data(withJSONObject: message.body) { Ablage.setzen(d, "vereinW"); WidgetCenter.shared.reloadAllTimelines() }; return }
            if message.name == "itcsSSO" { if let j = message.body as? [String: Any], let k = j["k"] as? String { SSO.merken(k, j["v"] as? String) }; return }
            if message.name == "itcsLive" { if let j = message.body as? [String: Any] { WatchBruecke.shared.senden(j); if #available(iOS 16.2, *) { LiveAkt.run(j) } }; return }   // + Apple Watch
            if message.name == "itcsRoute" { DispatchQueue.main.async { let p = AVRoutePickerView(frame: CGRect(x: -100, y: -100, width: 1, height: 1)); (self.web?.window ?? self.web)?.addSubview(p)
                    if let b = p.subviews.compactMap({ $0 as? UIButton }).first { b.sendActions(for: .touchUpInside) }; DispatchQueue.main.asyncAfter(deadline: .now() + 2) { p.removeFromSuperview() } }; return }
            if message.name == "itcsSnd" { if let j = message.body as? [String: Any] { NatTon.shared.spielen(j, web: web) }; return }
            if message.name == "itcsWach" { if let j = message.body as? [String: Any], (j["on"] as? Bool) == true { Wach.an() } else { Wach.aus() }; return }
            if message.name == "itcsBg" {
                guard let d = message.body as? [String: Any] else { return }
                if d["off"] != nil { cfg = nil; NatKern.shared.setzen(nil) } else { cfg = d; startGeo(); NatKern.shared.setzen(d["kern"] as? [String: Any]) }   // angemeldet → Ortung dauerhaft an   // 1032 nativer GPS-Kern
                return
            }
            guard let d = message.body as? [String: Any], let op = d["op"] as? String else { return }
            if op == "hb" { NatKern.shared.herzschlag = Date(); return }   // 1032 Seite lebt
            if op == "start" { startGeo() }
            else if op == "stop" && cfg == nil { stopGeo() }
        }

        func startGeo() {
            if lm.authorizationStatus == .notDetermined { lm.requestWhenInUseAuthorization() }
            if bereich.gps, Bundle.main.object(forInfoDictionaryKey: "UIBackgroundModes") != nil {
                lm.allowsBackgroundLocationUpdates = true            // Position läuft auch bei gesperrtem Bildschirm weiter
                lm.showsBackgroundLocationIndicator = true
            }
            if !watching { watching = true; lm.startUpdatingLocation() }
            if let l = lm.location { self.sendeOrt(l) }
        }

        func stopGeo() {
            if watching { watching = false; lm.stopUpdatingLocation() }
        }

        func locationManagerDidChangeAuthorization(_ m: CLLocationManager) {
            let s = m.authorizationStatus
            if s == .denied || s == .restricted {
                web?.evaluateJavaScript("window.__itcsGeoErr && window.__itcsGeoErr(1,'Standort in den iOS-Einstellungen für ITCS erlauben')")
            } else if watching { m.startUpdatingLocation() }
        }

        func locationManager(_ m: CLLocationManager, didUpdateLocations locs: [CLLocation]) {
            guard let l = locs.last else { return }
            self.sendeOrt(l)
            if cfg != nil { NatKern.shared.ort(l, hintergrund: imHintergrund) }   // 1032
            if imHintergrund, cfg != nil {
                let now = Date()
                if now.timeIntervalSince(lastPos) >= ((cfg?["every"] as? Double) ?? 2) { lastPos = now; nativPos(l) }
                if now.timeIntervalSince(lastPoll) >= 20 { lastPoll = now; nativPoll() }
            }
        }

        func sendeOrt(_ l: CLLocation) {   // Position an die Seite (navigator.geolocation-Ersatz)
            let spd = l.speed >= 0 ? String(l.speed) : "null"
            let hdg = l.course >= 0 ? String(l.course) : "null"
            let alt = l.verticalAccuracy >= 0 ? String(l.altitude) : "null"
            let js = "window.__itcsGeo && window.__itcsGeo(\(l.coordinate.latitude),\(l.coordinate.longitude),\(l.horizontalAccuracy),\(spd),\(hdg),\(alt),\(Int(l.timestamp.timeIntervalSince1970 * 1000)))"
            web?.evaluateJavaScript(js)
        }

        func nativPost(_ op: String, _ body: [String: Any], _ extraHeaders: [String: String] = [:]) {
            guard let c = cfg, let base = c["base"] as? String, let co = c["c"] as? String,
                  var comp = URLComponents(string: base) else { return }
            comp.queryItems = [URLQueryItem(name: "a", value: op), URLQueryItem(name: "c", value: co)]
            guard let url = comp.url, let data = try? JSONSerialization.data(withJSONObject: body) else { return }
            var r = URLRequest(url: url, timeoutInterval: 10)
            r.httpMethod = "POST"; r.httpBody = data
            r.setValue("application/json", forHTTPHeaderField: "Content-Type")
            if let t = c["tt"] as? String, !t.isEmpty { r.setValue(t, forHTTPHeaderField: "X-TToken") }
            if let t = c["ts"] as? String, !t.isEmpty { r.setValue(t, forHTTPHeaderField: "X-TSub") }
            for (k, v) in extraHeaders { r.setValue(v, forHTTPHeaderField: k) }
            let task = UIApplication.shared.beginBackgroundTask(withName: "itcs") {}
            URLSession.shared.dataTask(with: r) { _, _, _ in DispatchQueue.main.async { UIApplication.shared.endBackgroundTask(task) } }.resume()
        }

        // Position senden: Terminal (tgpos) oder allgemein (op + body aus der Seite, z. B. Zub-App: zb/gps)
        func nativPos(_ l: CLLocation) {
            guard let c = cfg else { return }
            if let op = c["op"] as? String {
                var b = (c["body"] as? [String: Any]) ?? [:]
                b["lat"] = l.coordinate.latitude; b["lon"] = l.coordinate.longitude; b["acc"] = Int(l.horizontalAccuracy)
                if l.speed >= 0 { b["spd"] = l.speed }
                nativPost(op, b, (c["headers"] as? [String: String]) ?? [:]); return
            }
            var b: [String: Any] = ["device": c["device"] ?? "", "vid": c["vid"] ?? "", "lat": l.coordinate.latitude, "lon": l.coordinate.longitude,
                                    "acc": Int(l.horizontalAccuracy), "age": max(0, Int(Date().timeIntervalSince(l.timestamp) * 1000))]
            if l.speed >= 0 { b["spd"] = l.speed }
            if l.course >= 0 && l.speed > 1 { b["hdg"] = Int(l.course) }
            nativPost("tgpos", b)
        }

        func nativPoll() {
            guard let c = cfg, c["op"] == nil else { return }   // nur Terminal: „noch da“
            nativPost("tpoll", ["device": c["device"] ?? "", "bg": true, "nat": true, "events": [Any](), "acks": [Any]()])
        }

        // --- Navigation
        func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let u = a.request.url else { return decisionHandler(.allow) }
            let s = (u.scheme ?? "").lowercased()
            let eigen = (u.host ?? "").hasSuffix("ibis-controll.de") || s == "about" || s == "blob" || s == "data"
            if ["tel", "mailto", "sms", "maps", "itms-apps", "whatsapp"].contains(s) || u.host == "maps.apple.com" || (!eigen && a.targetFrame?.isMainFrame == true && (s == "http" || s == "https")) {
                UIApplication.shared.open(u); return decisionHandler(.cancel)
            }
            decisionHandler(.allow)
        }

        // Apple Wallet: .pkpass (Mitgliedsausweis, Fahrkarte) nicht als Seite laden, sondern „Zu Wallet hinzufügen“ zeigen
        func webView(_ w: WKWebView, decidePolicyFor r: WKNavigationResponse, decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
            guard r.response.mimeType == "application/vnd.apple.pkpass", let u = r.response.url else { return decisionHandler(.allow) }
            decisionHandler(.cancel); model.laedt = false
            URLSession.shared.dataTask(with: u) { d, _, _ in
                DispatchQueue.main.async {
                    guard let d = d, let pass = try? PKPass(data: d), let vc = PKAddPassesViewController(pass: pass) else {
                        w.evaluateJavaScript("alert('Die Wallet-Karte konnte nicht geladen werden.')", completionHandler: nil); return }
                    var top = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first?.rootViewController
                    while let p = top?.presentedViewController { top = p }
                    top?.present(vc, animated: true)
                }
            }.resume()
        }
        func webView(_ w: WKWebView, didStartProvisionalNavigation n: WKNavigation!) { model.laedt = true }
        func webView(_ w: WKWebView, didFinish n: WKNavigation!) { model.laedt = false; model.fehler = nil; model.erstGeladen = true; model.aktionAusfuehren() }
        func webView(_ w: WKWebView, didCommit n: WKNavigation!) { DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { self.model.erstGeladen = true } }
        func webView(_ w: WKWebView, didFailProvisionalNavigation n: WKNavigation!, withError e: Error) { fail(e) }
        func webView(_ w: WKWebView, didFail n: WKNavigation!, withError e: Error) { fail(e) }
        func fail(_ e: Error) {
            model.laedt = false
            let ns = e as NSError
            if ns.code == NSURLErrorCancelled || ns.code == 102 { return }   // abgebrochen / „Frame load interrupted“
            model.fehler = e.localizedDescription
        }
        func webViewWebContentProcessDidTerminate(_ w: WKWebView) { w.reload() }   // iOS hat die Seite wegen Speicher beendet → neu laden

        // --- Fenster (target=_blank, window.open): gleiche Seite → hier öffnen, fremde Seite → Safari
        func webView(_ w: WKWebView, createWebViewWith c: WKWebViewConfiguration, for a: WKNavigationAction, windowFeatures f: WKWindowFeatures) -> WKWebView? {
            if let u = a.request.url {
                let eigen = (u.host ?? "").hasSuffix("ibis-controll.de") || u.host == w.url?.host
                if eigen { w.load(a.request) } else { UIApplication.shared.open(u) }
            }
            return nil
        }

        // --- Mikrofon/Kamera für Sprechfunk, Live-TV, QR
        @available(iOS 15.0, *)
        func webView(_ w: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin, initiatedByFrame frame: WKFrameInfo, type: WKMediaCaptureType, decisionHandler: @escaping (WKPermissionDecision) -> Void) {
            decisionHandler(.grant)
        }

        // --- alert / confirm / prompt wie im Browser
        func top() -> UIViewController? {
            let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
            var vc = scene?.windows.first(where: { $0.isKeyWindow })?.rootViewController
            while let p = vc?.presentedViewController { vc = p }
            return vc
        }

        func webView(_ w: WKWebView, runJavaScriptAlertPanelWithMessage m: String, initiatedByFrame f: WKFrameInfo, completionHandler: @escaping () -> Void) {
            let a = UIAlertController(title: nil, message: m, preferredStyle: .alert)
            a.addAction(UIAlertAction(title: NSLocalizedString("OK", comment: ""), style: .default) { _ in completionHandler() })
            if let t = top() { t.present(a, animated: true) } else { completionHandler() }
        }

        func webView(_ w: WKWebView, runJavaScriptConfirmPanelWithMessage m: String, initiatedByFrame f: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
            let a = UIAlertController(title: nil, message: m, preferredStyle: .alert)
            a.addAction(UIAlertAction(title: NSLocalizedString("Abbrechen", comment: ""), style: .cancel) { _ in completionHandler(false) })
            a.addAction(UIAlertAction(title: NSLocalizedString("OK", comment: ""), style: .default) { _ in completionHandler(true) })
            if let t = top() { t.present(a, animated: true) } else { completionHandler(false) }
        }

        func webView(_ w: WKWebView, runJavaScriptTextInputPanelWithPrompt p: String, defaultText d: String?, initiatedByFrame f: WKFrameInfo, completionHandler: @escaping (String?) -> Void) {
            let a = UIAlertController(title: nil, message: p, preferredStyle: .alert)
            a.addTextField { $0.text = d }
            a.addAction(UIAlertAction(title: NSLocalizedString("Abbrechen", comment: ""), style: .cancel) { _ in completionHandler(nil) })
            a.addAction(UIAlertAction(title: NSLocalizedString("OK", comment: ""), style: .default) { _ in completionHandler(a.textFields?.first?.text) })
            if let t = top() { t.present(a, animated: true) } else { completionHandler(nil) }
        }
    }
}

// Ersetzt navigator.geolocation in der Seite: Positionen kommen vom iPhone-GPS der App
let GEO_SHIM = """
(function(){
  if (!window.webkit || !window.webkit.messageHandlers || !window.webkit.messageHandlers.itcsGeo) return;
  var W = {}, n = 0, last = null, once = [];
  function post(op){ try { window.webkit.messageHandlers.itcsGeo.postMessage({op: op}); } catch(e){} }
  function pos(p){ return { coords: { latitude: p[0], longitude: p[1], accuracy: p[2], speed: p[3], heading: p[4], altitude: p[5], altitudeAccuracy: null }, timestamp: p[6] }; }
  window.__itcsGeo = function(la, lo, ac, sp, hd, al, ts){ last = [la, lo, ac, sp, hd, al, ts]; var P = pos(last);
    for (var k in W) { try { W[k].ok(P); } catch(e){} }
    var o = once; once = []; o.forEach(function(f){ try { f.ok(P); } catch(e){} });
    if (!Object.keys(W).length) post('stop'); };
  window.__itcsGeoErr = function(code, msg){ var E = { code: code, message: msg, PERMISSION_DENIED: 1, POSITION_UNAVAILABLE: 2, TIMEOUT: 3 };
    for (var k in W) { if (W[k].err) try { W[k].err(E); } catch(e){} }
    var o = once; once = []; o.forEach(function(f){ if (f.err) try { f.err(E); } catch(e){} }); };
  var geo = {
    getCurrentPosition: function(ok, err, opt){ var max = opt && opt.maximumAge || 0;
      if (last && Date.now() - last[6] <= Math.max(max, 3000)) { setTimeout(function(){ ok(pos(last)); }, 0); return; }
      var f = { ok: ok, err: err }; once.push(f); post('start');
      var to = opt && opt.timeout; if (to && to !== Infinity) setTimeout(function(){ var i = once.indexOf(f); if (i >= 0) { once.splice(i, 1); err && err({ code: 3, message: 'Zeitüberschreitung', TIMEOUT: 3 }); } }, to); },
    watchPosition: function(ok, err){ var id = ++n; W[id] = { ok: ok, err: err }; post('start'); if (last) setTimeout(function(){ if (W[id]) ok(pos(last)); }, 0); return id; },
    clearWatch: function(id){ delete W[id]; if (!Object.keys(W).length && !once.length) post('stop'); }
  };
  try { Object.defineProperty(navigator, 'geolocation', { value: geo, configurable: true }); } catch(e) { try { navigator.geolocation = geo; } catch(_){} }
})();
"""

// ------------------------------------------------------------------ iPhone-Widget (nur App „Fahrgastinfo“)
let APP_GROUP = "group.de.ibiscontroll.itcs"
private var widgetLetzt = Date.distantPast, widgetHalt = ""

func ohneHash(_ s: String) -> String { if let i = s.firstIndex(of: "#") { return String(s[..<i]) }; return s }
func kodiert(_ s: String) -> String { var a = CharacterSet.alphanumerics; a.insert(charactersIn: "-._~"); return s.addingPercentEncoding(withAllowedCharacters: a) ?? s }

// Die Seite schickt die Abfahrten der Widget-Haltestelle (nächste Stunden) → in die App-Gruppe, Widget neu zeichnen
func widgetSpeichern(_ body: Any, erzwingen: Bool = false) {
    guard JSONSerialization.isValidJSONObject(body), let d = try? JSONSerialization.data(withJSONObject: body) else { return }
    Ablage.setzen(d, "fasWidget")
    let h = ((body as? [String: Any])?["halt"] as? String) ?? ""
    if erzwingen || h != widgetHalt || Date().timeIntervalSince(widgetLetzt) > 5 * 60 {
        widgetHalt = h; widgetLetzt = Date(); WidgetCenter.shared.reloadAllTimelines()
    }
}

// 862: Verbindung des Lage-Widgets (Schlüssel aus der Leitstelle) in die App-Gruppe
func lageSpeichern(_ body: Any) {
    if let j = body as? [String: Any], j["weg"] != nil { Ablage.setzen(nil, "lageW") }
    else if JSONSerialization.isValidJSONObject(body), let d = try? JSONSerialization.data(withJSONObject: body) { Ablage.setzen(d, "lageW") }
    if let j = body as? [String: Any], let api = j["api"] as? String, let k = j["k"] as? String { WatchBruecke.shared.senden(["art": "lage", "lageApi": api, "lageK": k]) }   // 962 Lage auf der Apple Watch
    WidgetCenter.shared.reloadAllTimelines()
}

// 867: Gibt es in TestFlight einen neueren Build dieser App? (GitHub-Release „tf-<Build>“, das der Workflow nach dem Hochladen anlegt)
func tfNeuerBuild() async -> Int {
    let info = Bundle.main.infoDictionary ?? [:]
    guard let repo = info["ITCSRepo"] as? String, repo.contains("/"), let eigen = Int(info["CFBundleVersion"] as? String ?? "") else { return 0 }
    let ud = UserDefaults.standard, jetzt = Date().timeIntervalSince1970
    var neu = ud.integer(forKey: "tfNeu")
    if jetzt - ud.double(forKey: "tfZeit") > 6 * 3600, let url = URL(string: "https://api.github.com/repos/\(repo)/releases/latest") {
        var r = URLRequest(url: url); r.timeoutInterval = 10; r.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        if let (d, _) = try? await URLSession.shared.data(for: r), let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any], let tag = j["tag_name"] as? String, tag.hasPrefix("tf-") {
            let body = (j["body"] as? String) ?? "", n = Int(tag.dropFirst(3)) ?? 0
            neu = body.isEmpty || body.split(whereSeparator: { $0 == " " || $0 == "\n" || $0 == "," }).map(String.init).contains(MODUS) ? n : 0
            ud.set(neu, forKey: "tfNeu"); ud.set(jetzt, forKey: "tfZeit")
        }
    }
    return neu > eigen && neu != ud.integer(forKey: "tfWeg") ? neu : 0
}
