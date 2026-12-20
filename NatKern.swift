import Foundation
import CoreLocation
import AVFoundation

// 1032 Nativer GPS-Kern des Fahrerterminals: hält iOS die Seite im Hintergrund an, rechnet die App selbst weiter –
// welcher Halt als Nächstes kommt, Verspätung beim Abfahren, Ansage „Nächster Halt …“ und die Anzeige auf dem Sperrbildschirm.
// Die Halte der Fahrt (Name, Lage, Planzeit) schickt die Seite mit (Funktion t_natkern). Im Vordergrund macht das weiter die Seite.
final class NatKern {
    static let shared = NatKern()
    private var key = "", st: [(String, CLLocation, Double)] = [], idx = -1, amHalt = false, linie = "", farbe = "#1e6fd8", ziel = "", ann = true, live = false
    private var dl = 0, letzteAnsage = "", letzteLive = Date.distantPast
    private let sprache = AVSpeechSynthesizer()
    var herzschlag = Date.distantPast   // letztes Lebenszeichen der Seite – läuft sie noch, sagt sie selbst an

    func setzen(_ k: [String: Any]?) {
        guard let k, let ky = k["key"] as? String, let roh = k["st"] as? [[Any]] else { key = ""; st = []; idx = -1; return }
        if ky == key { return }
        key = ky; idx = -1; amHalt = false; dl = 0; letzteAnsage = ""
        st = roh.compactMap { x in
            guard x.count >= 4, let n = x[0] as? String, let la = (x[1] as? NSNumber)?.doubleValue, let lo = (x[2] as? NSNumber)?.doubleValue, let p = (x[3] as? NSNumber)?.doubleValue else { return nil }
            return (n, CLLocation(latitude: la, longitude: lo), p) }
        linie = k["linie"] as? String ?? ""; farbe = k["farbe"] as? String ?? "#1e6fd8"; ziel = k["ziel"] as? String ?? ""
        ann = (k["ann"] as? Bool) ?? true; live = (k["live"] as? Bool) ?? false
    }

    private func planZeit(_ sek: Double) -> Date {   // Planzeit (Sekunden ab Betriebstag-Beginn) → heutiges Datum
        var d = Calendar.current.startOfDay(for: Date()).addingTimeInterval(sek)
        if d.timeIntervalSinceNow < -12 * 3600 { d.addTimeInterval(86400) } else if d.timeIntervalSinceNow > 12 * 3600 { d.addTimeInterval(-86400) }
        return d
    }

    func ort(_ l: CLLocation, hintergrund hg: Bool) {
        let hintergrund = hg && Date().timeIntervalSince(herzschlag) > 20
        guard st.count > 1, l.horizontalAccuracy >= 0, l.horizontalAccuracy < 80 else { return }
        if idx < 0 {   // Start: nächstgelegener Halt, ggf. schon der folgende
            var b = 0, bd = Double.greatestFiniteMagnitude
            for (i, s) in st.enumerated() { let d = l.distance(from: s.1); if d < bd { bd = d; b = i } }
            if bd > 40, b < st.count - 1, l.distance(from: st[b + 1].1) < st[b].1.distance(from: st[b + 1].1) { b += 1 }
            idx = b; amHalt = l.distance(from: st[b].1) <= 35
        }
        guard idx < st.count else { return }
        let d = l.distance(from: st[idx].1)
        if !amHalt && d <= 35 { amHalt = true; dl = Int(Date().timeIntervalSince(planZeit(st[idx].2))); liveAktualisieren(hintergrund) }
        else if amHalt && d > 60 {   // Halt verlassen → nächster Halt
            amHalt = false; dl = Int(Date().timeIntervalSince(planZeit(st[idx].2)))
            if idx < st.count - 1 { idx += 1; ansage(hintergrund) }
            liveAktualisieren(hintergrund)
        } else if !amHalt, idx < st.count - 1, l.distance(from: st[idx + 1].1) + 20 < st[idx].1.distance(from: st[idx + 1].1), d > 150 {   // Halt ohne Stopp durchfahren
            idx += 1; ansage(hintergrund); liveAktualisieren(hintergrund)
        } else if hintergrund, Date().timeIntervalSince(letzteLive) > 60 { liveAktualisieren(hintergrund) }
    }

    private func ansage(_ hintergrund: Bool) {   // im Vordergrund sagt die Seite selbst an
        guard hintergrund, ann, idx < st.count else { return }
        let n = st[idx].0; guard n != letzteAnsage else { return }; letzteAnsage = n
        let t = (idx == st.count - 1 ? "Nächster Halt: \(n). Endstation, bitte alle aussteigen." : "Nächster Halt: \(n)")
        let u = AVSpeechUtterance(string: t); u.voice = AVSpeechSynthesisVoice(language: "de-DE"); u.rate = 0.48
        sprache.speak(u)
    }

    private func liveAktualisieren(_ hintergrund: Bool) {   // Sperrbildschirm (Funktion t_live) – nur wenn die Seite angehalten ist
        guard hintergrund, live, idx < st.count else { return }; letzteLive = Date()
        let z = planZeit(st[idx].2).addingTimeInterval(Double(max(0, dl)))
        let j: [String: Any] = ["op": "update", "art": "terminal", "titel": "Fahrerterminal", "linie": linie, "farbe": farbe, "ziel": ziel, "halt": st[idx].0,
                                "zeit": z.timeIntervalSince1970 * 1000, "dl": max(0, dl), "info": amHalt ? "an der Haltestelle" : "noch \(st.count - idx) Halt(e) · App rechnet selbst"]
        if #available(iOS 16.2, *) { LiveAkt.run(j) }
    }
}
