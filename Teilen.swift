import UIKit
import UniformTypeIdentifiers

// 1064 Teilen-Erweiterung der App „Fahrgastinfo“: Ort/Adresse aus Karten, Kalender, Kontakten oder Safari teilen →
// die App öffnet sich mit der Verbindung dorthin (Start = nächste Haltestelle am eigenen Standort).
@objc(TeilenVC)
final class TeilenVC: UIViewController {
    private let text = UILabel()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.06, green: 0.09, blue: 0.16, alpha: 1)
        text.text = "Suche Verbindung …"; text.textColor = .white; text.font = .systemFont(ofSize: 17, weight: .semibold)
        text.numberOfLines = 0; text.textAlignment = .center; text.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(text)
        NSLayoutConstraint.activate([text.centerXAnchor.constraint(equalTo: view.centerXAnchor), text.centerYAnchor.constraint(equalTo: view.centerYAnchor),
                                     text.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 24)])
        Task { await los() }
    }

    private func los() async {
        var teile: [String] = []
        for case let item as NSExtensionItem in extensionContext?.inputItems ?? [] {
            if let t = item.attributedContentText?.string, !t.isEmpty { teile.append(t) }
            for p in item.attachments ?? [] {
                if p.hasItemConformingToTypeIdentifier(UTType.url.identifier), let u = try? await p.loadItem(forTypeIdentifier: UTType.url.identifier) as? URL { teile.append(u.absoluteString) }
                else if p.hasItemConformingToTypeIdentifier(UTType.vCard.identifier), let d = try? await p.loadItem(forTypeIdentifier: UTType.vCard.identifier) as? Data, let s = String(data: d, encoding: .utf8) {
                    teile.append(vcardAdresse(s)) }
                else if p.hasItemConformingToTypeIdentifier(UTType.plainText.identifier), let s = try? await p.loadItem(forTypeIdentifier: UTType.plainText.identifier) as? String { teile.append(s) }
            }
        }
        let q = teile.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { text.text = "Kein Ort zum Teilen gefunden."; try? await Task.sleep(nanoseconds: 1_500_000_000); fertig(); return }
        // für den Fall, dass iOS das Öffnen der App nicht erlaubt: beim nächsten Öffnen der Fahrgastinfo übernehmen
        if let d = try? JSONSerialization.data(withJSONObject: ["q": String(q.prefix(500)), "t": Date().timeIntervalSince1970]) { Ablage.setzen(d, "teilenZiel") }
        let app = (Bundle.main.bundleIdentifier ?? "de.ibiscontroll.itcs.fas.share").replacingOccurrences(of: ".share", with: "")
        var c = URLComponents(); c.scheme = app; c.host = "ziel"; c.queryItems = [URLQueryItem(name: "q", value: String(q.prefix(500)))]
        if let u = c.url, oeffnen(u) { fertig(); return }
        text.text = "✓ Gemerkt – öffne jetzt die Fahrgastinfo, die Verbindung wird gleich angezeigt."
        try? await Task.sleep(nanoseconds: 2_200_000_000); fertig()
    }

    private func vcardAdresse(_ v: String) -> String {   // ADR;…:;;Straße;Ort;;PLZ;Land → „Straße PLZ Ort“
        for z in v.components(separatedBy: .newlines) where z.uppercased().hasPrefix("ADR") || z.uppercased().contains(".ADR") {
            if let i = z.firstIndex(of: ":") { let f = z[z.index(after: i)...].split(separator: ";", omittingEmptySubsequences: false).map(String.init)
                return [f.count > 2 ? f[2] : "", f.count > 5 ? f[5] : "", f.count > 3 ? f[3] : ""].filter { !$0.isEmpty }.joined(separator: " ").replacingOccurrences(of: "\\n", with: " ") } }
        return ""
    }

    private func oeffnen(_ u: URL) -> Bool {   // App aus der Erweiterung öffnen (über die Responder-Kette)
        let sel = NSSelectorFromString("openURL:options:completionHandler:")
        var r: UIResponder? = self
        while let x = r {
            if x.responds(to: sel), String(describing: type(of: x)).contains("Application") {
                typealias F = @convention(c) (AnyObject, Selector, NSURL, NSDictionary, AnyObject?) -> Void
                let f = unsafeBitCast(x.method(for: sel), to: F.self); f(x, sel, u as NSURL, NSDictionary(), nil); return true
            }
            r = x.next
        }
        return false
    }

    private func fertig() { extensionContext?.completeRequest(returningItems: nil, completionHandler: nil) }
}
