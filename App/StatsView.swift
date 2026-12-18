import SwiftUI
import Charts

/// Statistiche nel tempo: oggi, ultimi 7 giorni, da sempre.
struct StatsPage: View {
    @ObservedObject private var stats = Stats.shared
    @State private var period = Stats.Period.week
    @State private var confirming = false

    private static let italian = Locale(identifier: "it_IT")

    var body: some View {
        let s = stats.summary(period)
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Picker("Periodo", selection: $period) {
                    ForEach(Stats.Period.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                HStack(spacing: 10) {
                    number("Consumata", "\(s.used)%")
                    number("Ricariche", "\(s.sessions)")
                    number("Media al giorno", s.perDay.isEmpty ? "–" : "\(s.used / s.perDay.count)%")
                }
                card("Quando ricarichi") {
                    row("Ti colleghi in media al", s.averageFrom.map { "\($0)%" })
                    row("Scolleghi in media al", s.averageTo.map { "\($0)%" })
                    row("Resti collegato in media", s.averageHours.map(hours))
                    Text("Per la salute della batteria vanno bene tra il 20% e l'80-90%.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                if period != .day {
                    card("Consumo per giorno") {
                        if s.perDay.count < 2 {
                            Text("Servono almeno due giorni di dati.").font(.callout).foregroundStyle(.secondary)
                        } else {
                            Chart(s.perDay, id: \.day) { item in
                                BarMark(x: .value("Giorno", String(item.day.suffix(5))), y: .value("Consumo", item.used))
                                    .foregroundStyle(Color.accentColor)
                            }
                            .chartYAxis { AxisMarks { v in AxisGridLine(); AxisValueLabel { Text("\(v.as(Int.self) ?? 0)%") } } }
                            .frame(height: 130)
                        }
                    }
                }
                HStack {
                    Text("Raccolte dal \(stats.data.since.formatted(.dateTime.day().month().year().locale(Self.italian))). Sono stime.")
                        .font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Button("Azzera…", role: .destructive) { confirming = true }
                }
            }
            .padding(20)
        }
        .confirmationDialog("Azzerare tutte le statistiche?", isPresented: $confirming, titleVisibility: .visible) {
            Button("Azzera", role: .destructive) { stats.reset() }
            Button("Annulla", role: .cancel) {}
        } message: {
            Text("Si cancellano consumi e ricariche raccolti finora. Non si può annullare.")
        }
    }

    private func hours(_ value: Double) -> String {
        value < 1 ? "\(Int(value * 60)) min" : "\(value.formatted(.number.precision(.fractionLength(0...1)).locale(Self.italian))) ore"
    }

    private func row(_ title: String, _ value: String?) -> some View {
        HStack { Text(title); Spacer(); Text(value ?? "–").monospacedDigit().foregroundStyle(.secondary) }
    }

    private func number(_ title: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.system(size: 22, weight: .bold, design: .rounded))
            Text(title).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 10)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12))
    }

    private func card<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) { Text(title).font(.headline); content() }
            .frame(maxWidth: .infinity, alignment: .leading).padding(12)
            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12))
    }
}
