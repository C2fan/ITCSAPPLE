import Foundation
import Security

// Gemeinsame Ablage zwischen App und Widget über den Schlüsselbund (Keychain-Gruppe „TEAMID.de.ibiscontroll.itcs.shared“).
// Braucht – anders als eine App-Gruppe – keine Einrichtung im Apple-Portal: jedes Profil erlaubt Gruppen mit der eigenen Team-ID.
enum Ablage {
    static var gruppe: String? {
        guard let g = Bundle.main.object(forInfoDictionaryKey: "ITCSKeyGroup") as? String, !g.isEmpty, !g.hasPrefix("$"), !g.hasPrefix(".") else { return nil }
        return g
    }
    private static func basis(_ key: String) -> [String: Any]? {
        guard let g = gruppe else { return nil }
        return [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "itcs", kSecAttrAccount as String: key, kSecAttrAccessGroup as String: g]
    }
    static func setzen(_ d: Data?, _ key: String) {
        guard let q = basis(key) else { return }
        SecItemDelete(q as CFDictionary)
        guard let d = d else { return }
        var a = q; a[kSecValueData as String] = d; a[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(a as CFDictionary, nil)
    }
    static func lesen(_ key: String) -> Data? {
        guard var q = basis(key) else { return nil }
        q[kSecReturnData as String] = true; q[kSecMatchLimit as String] = kSecMatchLimitOne
        var r: AnyObject?
        return SecItemCopyMatching(q as CFDictionary, &r) == errSecSuccess ? r as? Data : nil
    }
}
