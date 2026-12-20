import SwiftUI
import UIKit

// 971 „ITCS“ – alles in einer App. Startet nur mit einem Freischalt-Passwort aus der Leitstelle (Werkzeuge → ITCS-App – Freigaben).
// Jede Person sieht nur die Bereiche, die dort für sie angehakt sind. Sperren/Ablauf wirkt beim nächsten Öffnen der App.

final class Freigabe: ObservableObject {
    @Published var token: String? = Freigabe.lesen("az.token")
    @Published var name: String = Freigabe.lesen("az.name") ?? ""
    @Published var bereiche: [String] = (Freigabe.lesen("az.bereiche") ?? "").split(separator: ",").map(String.init)
    @Published var server: String = ""
    @Published var fehler: String? = nil
    @Published var laedt = false

    static func lesen(_ k: String) -> String? { if let d = Ablage.lesen(k) { return String(data: d, encoding: .utf8) }; return UserDefaults.standard.string(forKey: k) }
    static func setzen(_ v: String?, _ k: String) {
        if Ablage.gruppe != nil { Ablage.setzen(v?.data(using: .utf8), k) } else if let v = v { UserDefaults.standard.set(v, forKey: k) } else { UserDefaults.standard.removeObject(forKey: k) }
    }
    var geraet: String { UIDevice.current.model + " " + UIDevice.current.systemVersion }
    var appVer: String { let v = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?", b = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"; return v + " (" + b + ")" }

    private func anfrage(_ body: [String: Any]) async -> ([String: Any]?, Int) {
        guard let u = URL(string: SERVER + "api.php?a=appfrei") else { return (nil, 0) }
        var r = URLRequest(url: u, timeoutInterval: 15); r.httpMethod = "POST"; r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        var b = body; b["geraet"] = geraet; b["ver"] = appVer
        r.httpBody = try? JSONSerialization.data(withJSONObject: b)
        guard let res = try? await URLSession.shared.data(for: r) else { return (nil, 0) }
        let (d, resp) = res
        return ((try? JSONSerialization.jsonObject(with: d)) as? [String: Any], (resp as? HTTPURLResponse)?.statusCode ?? 0)
    }
    @MainActor private func uebernehmen(_ j: [String: Any]) {
        token = j["token"] as? String; name = j["name"] as? String ?? ""; bereiche = j["bereiche"] as? [String] ?? []; server = j["server"] as? String ?? ""
        Freigabe.setzen(token, "az.token"); Freigabe.setzen(name, "az.name"); Freigabe.setzen(bereiche.joined(separator: ","), "az.bereiche")
    }
    @MainActor func freischalten(_ pw: String) async {
        laedt = true; fehler = nil; defer { laedt = false }
        let (j, _) = await anfrage(["pw": pw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()])
        guard let j = j else { fehler = "Keine Verbindung zum Server"; return }
        if j["ok"] as? Bool == true { uebernehmen(j) } else { fehler = j["error"] as? String ?? "Freischaltung fehlgeschlagen" }
    }
    @MainActor func pruefen() async {   // beim Start: noch gültig? (ohne Netz bleibt die App mit den gemerkten Bereichen nutzbar)
        guard let t = token else { return }
        let (j, code) = await anfrage(["token": t])
        guard let j = j else { return }
        if j["ok"] as? Bool == true { uebernehmen(j) } else if code == 401 || j["gesperrt"] as? Bool == true { abmelden(); fehler = j["error"] as? String }
    }
    @MainActor func abmelden() { token = nil; name = ""; bereiche = []; ["az.token", "az.name", "az.bereiche"].forEach { Freigabe.setzen(nil, $0) } }
}

func alleBereiche() -> [Bereich] { TERMINALS + ["zub", "leitstelle", "fas", "karte", "fahrschule", "mitglieder"].compactMap { APPS[$0] } }

struct AlleScreen: View {
    @StateObject private var fg = Freigabe()
    @State private var offen: Bereich? = nil
    @AppStorage("az.letzter") private var letzter = ""
    var body: some View {
        Group {
            if fg.token == nil { FreischaltView(fg: fg) }
            else if let b = offen { WebScreen(bereich: adresse(b), zurueck: { offen = nil }).id(b.id) }
            else { UebersichtView(fg: fg) { b in letzter = b.id; offen = b } }
        }
        .task { await fg.pruefen(); if offen == nil, fg.bereiche.count == 1, let b = alleBereiche().first(where: { $0.id == fg.bereiche[0] }) { offen = b } }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in Task { await fg.pruefen(); if fg.token == nil { offen = nil } } }
    }
}

struct FreischaltView: View {
    @ObservedObject var fg: Freigabe
    @State private var pw = ""
    var body: some View {
        VStack(spacing: 18) {
            Spacer()
            Image(systemName: "lock.shield.fill").font(.system(size: 64)).foregroundColor(.white.opacity(0.9))
            Text("ITCS").font(.largeTitle.bold()).foregroundColor(.white)
            Text("Diese App ist nur für freigegebene Personen.\nBitte das Freischalt-Passwort von der Leitstelle eingeben.").multilineTextAlignment(.center).foregroundColor(.white.opacity(0.75)).font(.callout)
            SecureField("z. B. AB12-CD34-EF56", text: $pw).textInputAutocapitalization(.characters).disableAutocorrection(true)
                .padding(14).background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.12))).foregroundColor(.white).frame(maxWidth: 360)
                .onSubmit { Task { await fg.freischalten(pw) } }
            Button { Task { await fg.freischalten(pw) } } label: { HStack { if fg.laedt { ProgressView().tint(.white) }; Text("Freischalten").bold() }.frame(maxWidth: 360).padding(.vertical, 6) }
                .buttonStyle(.borderedProminent).disabled(pw.count < 4 || fg.laedt)
            if let f = fg.fehler { Text(f).foregroundColor(Color(red: 1, green: 0.55, blue: 0.5)).font(.callout).multilineTextAlignment(.center) }
            Spacer(); Text("App " + fg.appVer).font(.caption2).foregroundColor(.white.opacity(0.4))
        }.padding(24).frame(maxWidth: .infinity, maxHeight: .infinity).background(Color(red: 0.06, green: 0.09, blue: 0.16).ignoresSafeArea())
    }
}

struct UebersichtView: View {
    @ObservedObject var fg: Freigabe
    let oeffnen: (Bereich) -> Void
    @State private var abm = false
    var body: some View {
        let L = alleBereiche().filter { fg.bereiche.contains($0.id) }
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) { Text("ITCS").font(.largeTitle.bold()); Text("Hallo " + (fg.name.split(separator: " ").first.map(String.init) ?? "") + " – wähle einen Bereich").font(.callout).foregroundColor(.white.opacity(0.7)) }
                    Spacer()
                    Menu { Button("Neu prüfen") { Task { await fg.pruefen() } }; Button("Abmelden (Passwort neu eingeben)", role: .destructive) { abm = true } } label: { Image(systemName: "person.crop.circle").font(.system(size: 28)) }
                }.foregroundColor(.white)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12)], spacing: 12) {
                    ForEach(L) { b in
                        Button { oeffnen(b) } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                Image(systemName: b.icon).font(.system(size: 30, weight: .semibold))
                                Text(b.name).font(.headline).lineLimit(1).minimumScaleFactor(0.7)
                                Text(b.sub).font(.caption).foregroundColor(.white.opacity(0.7)).lineLimit(2)
                            }.frame(maxWidth: .infinity, minHeight: 110, alignment: .topLeading).padding(14)
                            .background(RoundedRectangle(cornerRadius: 16).fill(b.id.hasPrefix("t_") ? Color(red: 0.0, green: 0.41, blue: 0.71) : b.id == "zub" || b.id == "karte" ? Color(red: 0.0, green: 0.52, blue: 0.24) : Color(red: 0.2, green: 0.25, blue: 0.36)))
                            .foregroundColor(.white)
                        }
                    }
                }
                if L.isEmpty { Text("Für dich sind noch keine Bereiche freigegeben – bitte bei der Leitstelle melden.").foregroundColor(.white.opacity(0.7)) }
                Text("App " + fg.appVer + (fg.server.isEmpty ? "" : " · Server " + fg.server)).font(.caption2).foregroundColor(.white.opacity(0.4)).padding(.top, 10)   // 929 eine Versionsangabe für alles
            }.padding(18)
        }
        .background(Color(red: 0.06, green: 0.09, blue: 0.16).ignoresSafeArea())
        .confirmationDialog("Abmelden?", isPresented: $abm, titleVisibility: .visible) { Button("Abmelden", role: .destructive) { fg.abmelden() } } message: { Text("Danach braucht die App wieder das Freischalt-Passwort.") }
    }
}
