import UIKit
import Foundation
import CoreLocation
import CoreMotion
import UserNotifications

// 1056 Reisebegleiter startet automatisch (App „Fahrgastinfo“, eigener Schalter im Menü, Standard aus):
// iOS weckt die App bei größeren Ortswechseln; fährt man gerade (Bewegungssensor: Fahrzeug) und passt Position + Tempo
// zu einem Bus/einer Bahn im Fahrgastbetrieb, kommt eine Mitteilung „Reisebegleiter starten?“ – Tipp öffnet die Fahrt.
final class AutoBegleit: NSObject, CLLocationManagerDelegate {
    static let shared = AutoBegleit()
    private let lm = CLLocationManager(), bew = CMMotionActivityManager()
    private var pruefe = false
    static var an: Bool { get { UserDefaults.standard.bool(forKey: "autoBegleit") } set { UserDefaults.standard.set(newValue, forKey: "autoBegleit"); newValue ? shared.starten() : shared.stoppen() } }

    func starten() {
        guard AutoBegleit.an, CLLocationManager.significantLocationChangeMonitoringAvailable() else { return }
        lm.delegate = self; lm.desiredAccuracy = kCLLocationAccuracyBest
        if lm.authorizationStatus != .authorizedAlways { lm.requestAlwaysAuthorization() }
        lm.startMonitoringSignificantLocationChanges()
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }
    func stoppen() { lm.stopMonitoringSignificantLocationChanges(); lm.stopUpdatingLocation() }

    func locationManagerDidChangeAuthorization(_ m: CLLocationManager) { if AutoBegleit.an && m.authorizationStatus == .authorizedAlways { m.startMonitoringSignificantLocationChanges() } }

    func locationManager(_ m: CLLocationManager, didUpdateLocations locs: [CLLocation]) {
        guard AutoBegleit.an, let l = locs.last else { return }
        if pruefe { pruefe = false; m.stopUpdatingLocation(); frage(l); return }
        guard CMMotionActivityManager.isActivityAvailable() else { genau(); return }
        bew.queryActivityStarting(from: Date().addingTimeInterval(-180), to: Date(), to: .main) { [weak self] a, _ in   // fährt man gerade?
            if (a ?? []).contains(where: { $0.automotive && $0.confidence != .low }) { self?.genau() } }
    }
    private func genau() { pruefe = true; lm.startUpdatingLocation(); DispatchQueue.main.asyncAfter(deadline: .now() + 20) { [weak self] in if self?.pruefe == true { self?.pruefe = false; self?.lm.stopUpdatingLocation() } } }

    private func frage(_ l: CLLocation) {
        let basis = UserDefaults.standard.string(forKey: "adresse.fas").flatMap { $0.isEmpty ? nil : $0 } ?? (SERVER + "ris/")
        guard var c = URLComponents(string: SERVER + "api.php") else { return }
        c.queryItems = [URLQueryItem(name: "a", value: "welcherbus"), URLQueryItem(name: "lat", value: String(l.coordinate.latitude)), URLQueryItem(name: "lon", value: String(l.coordinate.longitude))] + (l.speed >= 0 ? [URLQueryItem(name: "spd", value: String(l.speed))] : [])
        guard let u = c.url else { return }
        let task = UIApplicationHelfer.beginn()
        URLSession.shared.dataTask(with: u) { d, _, _ in
            defer { UIApplicationHelfer.ende(task) }
            guard let d, let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any], let f = j["fz"] as? [String: Any],
                  let b = f["b"] as? String, let i = f["i"] as? Int else { return }
            let schl = b + ":" + String(i); let alt = UserDefaults.standard.string(forKey: "autoBegleitLetzt") ?? ""
            if alt == schl { return }; UserDefaults.standard.set(schl, forKey: "autoBegleitLetzt")
            let n = UNMutableNotificationContent()
            n.title = "🚍 Unterwegs mit Linie \(f["l"] as? String ?? "")?"; n.body = "Richtung \(f["z"] as? String ?? "") – Reisebegleiter mit Ausstiegs-Wecker starten"
            var a = CharacterSet.alphanumerics; a.insert(charactersIn: "-._~")
            n.userInfo = ["url": ohneHash(basis) + "#/fahrt/" + (b.addingPercentEncoding(withAllowedCharacters: a) ?? b) + "/" + String(i)]
            if #available(iOS 15.0, *) { n.interruptionLevel = .timeSensitive }
            UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "itcs-autobegleit", content: n, trigger: nil))
        }.resume()
    }
}

enum UIApplicationHelfer {
    static func beginn() -> UIBackgroundTaskIdentifier { UIApplication.shared.beginBackgroundTask(withName: "itcs-auto") {} }
    static func ende(_ t: UIBackgroundTaskIdentifier) { DispatchQueue.main.async { UIApplication.shared.endBackgroundTask(t) } }
}
