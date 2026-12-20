import UIKit
import UserNotifications
import ActivityKit

// 874/875/961/964 Push-Mitteilungen: Gerät bei Apple anmelden, Token an die Webseite geben (die meldet es mit Firma/Fahrzeug/Rolle am Server an),
// Mitteilungen auch im Vordergrund zeigen, Antworten direkt aus der Mitteilung (Text bzw. Zusagen/Absagen) an den Server schicken.
final class PushDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    static var token: String? { UserDefaults.standard.string(forKey: "pushToken") }
    static let neu = Notification.Name("itcsPushToken")
    static let oeffnen = Notification.Name("itcsPushOeffnen")

    func applicationWillTerminate(_ app: UIApplication) {   // App weggewischt: Zub-Live-Aktivität sofort beenden
        let fertig = DispatchSemaphore(value: 0)
        guard #available(iOS 16.2, *) else { return }
        Task.detached { for a in Activity<ITCSLiveAttribute>.activities where a.attributes.art == "zub" { await a.end(nil, dismissalPolicy: .immediate) }; fertig.signal() }
        _ = fertig.wait(timeout: .now() + 2)
    }
    func application(_ app: UIApplication, didFinishLaunchingWithOptions o: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        let c = UNUserNotificationCenter.current(); c.delegate = self
        let antw = UNTextInputNotificationAction(identifier: "ANTWORT", title: NSLocalizedString("Antworten", comment: ""), options: [], textInputButtonTitle: NSLocalizedString("Senden", comment: ""), textInputPlaceholder: NSLocalizedString("Antwort …", comment: ""))
        let ok = UNNotificationAction(identifier: "OK", title: NSLocalizedString("Verstanden", comment: ""), options: [])
        let zu = UNNotificationAction(identifier: "ZUSAGEN", title: NSLocalizedString("✅ Zusagen", comment: ""), options: [])
        let ab = UNNotificationAction(identifier: "ABSAGEN", title: NSLocalizedString("❌ Absagen", comment: ""), options: [.destructive])
        c.setNotificationCategories([UNNotificationCategory(identifier: "NACHRICHT", actions: [antw, ok], intentIdentifiers: [], options: []),
                                     UNNotificationCategory(identifier: "EINSATZ", actions: [zu, ab], intentIdentifiers: [], options: [])])
        c.requestAuthorization(options: [.alert, .sound, .badge]) { erlaubt, _ in
            if erlaubt { DispatchQueue.main.async { app.registerForRemoteNotifications() } } }
        return true
    }
    func application(_ app: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken d: Data) {
        let t = d.map { String(format: "%02x", $0) }.joined()
        UserDefaults.standard.set(t, forKey: "pushToken"); NotificationCenter.default.post(name: PushDelegate.neu, object: t)
    }
    func application(_ app: UIApplication, didFailToRegisterForRemoteNotificationsWithError e: Error) { print("Push nicht verfügbar:", e.localizedDescription) }
    // auch bei offener App als Banner zeigen
    func userNotificationCenter(_ c: UNUserNotificationCenter, willPresent n: UNNotification, withCompletionHandler h: @escaping (UNNotificationPresentationOptions) -> Void) {
        if #available(iOS 14.0, *) { h([.banner, .list, .sound, .badge]) } else { h([.alert, .sound, .badge]) }
    }
    func userNotificationCenter(_ c: UNUserNotificationCenter, didReceive r: UNNotificationResponse, withCompletionHandler h: @escaping () -> Void) {
        let info = r.notification.request.content.userInfo
        if r.actionIdentifier == UNNotificationDefaultActionIdentifier {   // Tipp auf die Mitteilung → passende Seite öffnen
            if let u = info["url"] as? String { NotificationCenter.default.post(name: PushDelegate.oeffnen, object: u) }
            h(); return
        }
        var b: [String: Any] = ["aid": info["aid"] as? String ?? "", "wahl": r.actionIdentifier, "tok": PushDelegate.token ?? ""]
        if let t = r as? UNTextInputNotificationResponse { b["text"] = t.userText }
        guard let u = URL(string: SERVER + "api.php?a=pushaktion") else { h(); return }
        var q = URLRequest(url: u, timeoutInterval: 20); q.httpMethod = "POST"; q.setValue("application/json", forHTTPHeaderField: "Content-Type")
        q.httpBody = try? JSONSerialization.data(withJSONObject: b)
        URLSession.shared.dataTask(with: q) { _, _, _ in h() }.resume()   // läuft auch, wenn die App dafür kurz im Hintergrund geweckt wird
    }
}

// JavaScript für die Webseite: window.ITCS_PUSH = { tok, bundle, app } + Ereignis „itcs-push“
func pushJS() -> String? {
    guard let t = PushDelegate.token else { return nil }
    let b = Bundle.main.bundleIdentifier ?? ""
    return "window.ITCS_PUSH = { tok: '\(t)', bundle: '\(b)', app: '\(MODUS)' }; try { dispatchEvent(new CustomEvent('itcs-push', { detail: window.ITCS_PUSH })); } catch (e) {}"
}

// 883 Aussteige-Wecker: lokale Erinnerung (klingelt auch bei geschlossener App); die Seite stellt sie bei jeder neuen Prognose neu
func weckerStellen(_ j: [String: Any]) {
    let c = UNUserNotificationCenter.current(), id = "itcs-wecker-" + ((j["id"] as? String) ?? "reise")
    c.removePendingNotificationRequests(withIdentifiers: [id])
    if (j["op"] as? String) == "weg" { return }
    guard let at = (j["at"] as? Double) ?? (j["at"] as? Int).map(Double.init) else { return }
    let rest = Date(timeIntervalSince1970: at / 1000).timeIntervalSinceNow
    guard rest > 5, rest < 12 * 3600 else { return }
    let n = UNMutableNotificationContent(); n.title = (j["titel"] as? String) ?? "Gleich aussteigen"; n.body = (j["text"] as? String) ?? ""; n.sound = .default
    if #available(iOS 15.0, *) { n.interruptionLevel = .timeSensitive }
    c.add(UNNotificationRequest(identifier: id, content: n, trigger: UNTimeIntervalNotificationTrigger(timeInterval: rest, repeats: false)))
}
