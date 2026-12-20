import WidgetKit
import SwiftUI

// 947 Anzeige auf dem Zifferblatt der Apple Watch: nächster Halt / Ausstieg mit Countdown (bzw. Lage). Die Watch-App legt den Stand ab.
struct UEintrag: TimelineEntry { let date: Date; let d: [String: Any] }
struct UProvider: TimelineProvider {
    func lesen() -> [String: Any] { guard let raw = Ablage.lesen("uhrStand"), let j = (try? JSONSerialization.jsonObject(with: raw)) as? [String: Any] else { return [:] }; return j }
    func placeholder(in context: Context) -> UEintrag { UEintrag(date: Date(), d: ["linie": "S9", "halt": "Haltern", "zeit": (Date().timeIntervalSince1970 + 300) * 1000, "farbe": "#00843d"]) }
    func getSnapshot(in context: Context, completion: @escaping (UEintrag) -> Void) { completion(context.isPreview ? placeholder(in: context) : UEintrag(date: Date(), d: lesen())) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<UEintrag>) -> Void) {
        let d = lesen(); var ende = Date().addingTimeInterval(15 * 60)
        if let z = d["zeit"] as? Double { ende = max(Date().addingTimeInterval(60), Date(timeIntervalSince1970: z / 1000).addingTimeInterval(120)) }
        completion(Timeline(entries: [UEintrag(date: Date(), d: d)], policy: .after(ende)))
    }
}
func uFarbe(_ hex: String) -> Color {
    var s = hex; if s.hasPrefix("#") { s.removeFirst() }; if s.count == 3 { s = s.map { "\($0)\($0)" }.joined() }
    let v = UInt64(s, radix: 16) ?? 0x1e6fd8
    return Color(red: Double((v >> 16) & 0xff) / 255, green: Double((v >> 8) & 0xff) / 255, blue: Double(v & 0xff) / 255)
}
struct UAnsicht: View {
    @Environment(\.widgetFamily) var fam
    let e: UEintrag
    var body: some View { inhalt.containerBackground(.clear, for: .widget) }
    var zeit: Date? { (e.d["zeit"] as? Double).map { Date(timeIntervalSince1970: $0 / 1000) } }
    var linie: String { e.d["linie"] as? String ?? "" }
    var halt: String { e.d["halt"] as? String ?? "" }
    @ViewBuilder var inhalt: some View {
        if let n = e.d["lageFz"] as? Int, linie.isEmpty {   // Lage (Leitstelle)
            switch fam {
            case .accessoryInline: Text("🚍 \(n) · ⏱ \(e.d["lageSpaet"] as? Int ?? 0)")
            case .accessoryCircular: VStack(spacing: 0) { Text("⏱").font(.system(size: 11)); Text("\(e.d["lageSpaet"] as? Int ?? 0)").font(.system(size: 18, weight: .bold)) }
            default: VStack(alignment: .leading) { Text("Lage").font(.headline); Text("🚍 \(n)  ⏱ \(e.d["lageSpaet"] as? Int ?? 0)  🚨 \(e.d["lageNotruf"] as? Int ?? 0)") }
            }
        } else if halt.isEmpty || zeit == nil {
            switch fam { case .accessoryInline: Text("ITCS"); case .accessoryCircular: Image(systemName: "tram.fill"); default: Text("ITCS – keine Fahrt").font(.system(size: 13)) }
        } else if let z = zeit {
            switch fam {
            case .accessoryInline: Text("\(linie) \(halt) ") + Text(z, style: .timer)
            case .accessoryCircular:
                VStack(spacing: 0) { Text(linie).font(.system(size: 11, weight: .heavy)).foregroundColor(uFarbe(e.d["farbe"] as? String ?? "#1e6fd8")); Text(z, style: .timer).font(.system(size: 13, weight: .bold)).monospacedDigit().multilineTextAlignment(.center) }
            case .accessoryCorner: Text(z, style: .timer).monospacedDigit().widgetLabel { Text("\(linie) \(halt)") }
            default:
                VStack(alignment: .leading, spacing: 1) {
                    HStack { Text(linie).font(.system(size: 13, weight: .heavy)).foregroundColor(uFarbe(e.d["farbe"] as? String ?? "#1e6fd8")); Text(e.d["ziel"] as? String ?? "").font(.system(size: 12)).lineLimit(1) }
                    Text(halt).font(.system(size: 14, weight: .bold)).lineLimit(1)
                    HStack { Text(z, style: .timer).font(.system(size: 14, weight: .semibold)).monospacedDigit(); let dl = (e.d["dl"] as? Int) ?? 0; if dl >= 60 { Text("+\(dl / 60)").foregroundColor(.orange) } }
                }
            }
        }
    }
}
@main
struct UhrWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ITCSUhr", provider: UProvider()) { e in UAnsicht(e: e) }
            .configurationDisplayName("ITCS")
            .description("Nächster Halt bzw. Ausstieg mit Countdown.")
            .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline, .accessoryCorner])
    }
}
