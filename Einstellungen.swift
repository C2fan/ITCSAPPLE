import SwiftUI
import WebKit
import BackgroundTasks
import WidgetKit
import AVKit

// 956/957/978 Einstellungen – auch unter iPhone-Einstellungen → (App-Name): Adresse, Schriftgröße, Darstellung.
// Schriftgröße „System“ folgt der iPhone-Textgröße (Einstellungen → Anzeige & Helligkeit → Textgröße), Darstellung „System“ dem Dunkelmodus.
enum Einst {
    static let ud = UserDefaults.standard
    static func registrieren() { ud.register(defaults: ["einst.schrift": 0, "einst.darstellung": 0, "einst.adresse": ""]) }
    static var zoom: CGFloat {
        let s = ud.integer(forKey: "einst.schrift"); if s > 0 { return CGFloat(s) / 100 }
        switch UIApplication.shared.preferredContentSizeCategory {
        case .extraSmall: return 0.85
        case .small: return 0.9
        case .medium: return 0.95
        case .large: return 1.0
        case .extraLarge: return 1.1
        case .extraExtraLarge: return 1.2
        case .extraExtraExtraLarge: return 1.3
        case .accessibilityMedium, .accessibilityLarge: return 1.4
        case .accessibilityExtraLarge, .accessibilityExtraExtraLarge, .accessibilityExtraExtraExtraLarge: return 1.6
        default: return 1.0
        }
    }
    static var farbschema: ColorScheme? { switch ud.integer(forKey: "einst.darstellung") { case 1: return .light; case 2: return .dark; default: return nil } }
    static var stil: UIUserInterfaceStyle { switch ud.integer(forKey: "einst.darstellung") { case 1: return .light; case 2: return .dark; default: return .unspecified } }
    static func anwenden(_ w: WKWebView) {
        if #available(iOS 14.0, *) { let z = zoom; if abs(w.pageZoom - z) > 0.01 { w.pageZoom = z } }
        if w.overrideUserInterfaceStyle != stil { w.overrideUserInterfaceStyle = stil }
    }
    // Adresse aus den iPhone-Einstellungen (gilt für die App, wenn im App-Menü keine eigene gesetzt ist)
    static var adresse: String? { let a = (ud.string(forKey: "einst.adresse") ?? "").trimmingCharacters(in: .whitespaces); return a.isEmpty ? nil : (a.lowercased().hasPrefix("http") ? a : "https://" + a) }
}

// 974 QR aus der Leitstelle: „…://oeffne?u=<Adresse>“ – nur Seiten auf dem eigenen Server
func qrZiel(_ url: URL, basis: String) -> URL? {
    guard url.host == "oeffne", let s = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "u" })?.value,
          let u = URL(string: s), u.scheme == "https", let h = u.host else { return nil }
    let erlaubt = Set([URL(string: SERVER)?.host, URL(string: basis)?.host].compactMap { $0 })
    return erlaubt.contains(h) || h.hasSuffix(".ibis-controll.de") ? u : nil
}

// 976 Hintergrund-Aktualisierung: iOS weckt die App (meist nachts/beim Laden) – Seite unsichtbar laden, damit Fahrpläne,
// Kurse und Karten im Speicher (Service-Worker) aktuell sind, und alle Widgets neu laden.
let BG_AKTUELL = "de.ibiscontroll.itcs.aktuell"
final class Auffrischer: NSObject, WKNavigationDelegate {
    static let shared = Auffrischer()
    private var web: WKWebView?; private var task: BGTask?
    func registrieren() {
        _ = BGTaskScheduler.shared.register(forTaskWithIdentifier: BG_AKTUELL, using: nil) { t in self.lauf(t) }
        NotificationCenter.default.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { _ in self.planen() }
    }
    func planen() {
        let r = BGAppRefreshTaskRequest(identifier: BG_AKTUELL); r.earliestBeginDate = Date(timeIntervalSinceNow: 3 * 3600)
        try? BGTaskScheduler.shared.submit(r)
    }
    private func lauf(_ t: BGTask) {
        planen(); WidgetCenter.shared.reloadAllTimelines()
        guard MODUS != "alle", let u = URL(string: meinBereich().url) else { t.setTaskCompleted(success: true); return }
        t.expirationHandler = { [weak self] in self?.ende(false) }
        DispatchQueue.main.async {
            self.ende(false); self.task = t
            let cfg = WKWebViewConfiguration(); cfg.websiteDataStore = .default()
            if #available(iOS 14.0, *) { cfg.limitsNavigationsToAppBoundDomains = true }
            let uc = WKUserContentController()
            uc.addUserScript(WKUserScript(source: "window.__itcsNative = true; window.__itcsHintergrund = true;", injectionTime: .atDocumentStart, forMainFrameOnly: true))
            cfg.userContentController = uc
            let w = WKWebView(frame: CGRect(x: 0, y: 0, width: 390, height: 800), configuration: cfg); w.navigationDelegate = self
            self.web = w; w.load(URLRequest(url: u))
            DispatchQueue.main.asyncAfter(deadline: .now() + 20) { [weak self] in if self?.task === t { self?.ende(true) } }
        }
    }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { ende(false) }
    private func ende(_ ok: Bool) {
        let fertig = { guard let t = self.task else { return }; self.task = nil; self.web?.stopLoading(); self.web = nil; t.setTaskCompleted(success: ok) }
        if Thread.isMainThread { fertig() } else { DispatchQueue.main.async(execute: fertig) }
    }
}

// 1033 Ansagen über Bluetooth oder AirPlay: Auswahl des Lautsprechers (z. B. Bus-Lautsprecher per Bluetooth, Apple TV/AirPlay-Box)
enum Lautsprecher {
    static func waehlen() {
        let p = AVRoutePickerView(frame: CGRect(x: 0, y: 0, width: 1, height: 1)); p.prioritizesVideoDevices = false
        guard let w = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first else { return }
        w.addSubview(p)
        for v in p.subviews { if let b = v as? UIButton { b.sendActions(for: .touchUpInside); break } }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { p.removeFromSuperview() }
    }
}
