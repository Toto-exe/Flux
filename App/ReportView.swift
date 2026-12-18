import SwiftUI
import Charts

/// Il monitoraggio: tre numeri, la carica nel tempo, i consigli e chi ha consumato.
struct ReportContent: View {
    var data: ReportData
    var drainPerHour: Double

    private static let italian = Locale(identifier: "it_IT")

    private var gained: Double { ReportData.percent(data.saved) }

    private func short(_ value: Double) -> String {
        value > 0 && value < 0.1 ? "<0,1"
            : value.formatted(.number.precision(.fractionLength(0...1)).locale(Self.italian))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                number("Usata oggi", "\(data.used)%", .primary)
                number("Recuperata", "≈ \(short(gained))%", .green)
                number("Tempo in più", "≈ \(Int((gained / max(drainPerHour, 1) * 60).rounded())) min", .green)
            }
            card("Carica nelle ultime 24 ore") {
                if data.samples.count < 2 {
                    empty
                } else {
                    levelChart
                    Text("Linea verde: in carica. Linea blu: a batteria. Fascia verde chiara: 20-90%, la zona ideale.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            card("Ricarica") {
                let s = Stats.shared.summary(.all)
                if s.sessions > 0 {
                    Text("Di solito attacchi al \(s.averageFrom ?? 0)% e stacchi al \(s.averageTo ?? 0)%"
                         + (s.averageHours.map { ", dopo circa \(String(format: "%.1f", $0).replacingOccurrences(of: ".", with: ",")) ore" } ?? "") + ". Dettagli in Statistiche.")
                        .font(.callout).fixedSize(horizontal: false, vertical: true)
                }
                if data.tips.isEmpty { empty }
                ForEach(data.tips) { tip in
                    Label {
                        Text(tip.text).fixedSize(horizontal: false, vertical: true)
                    } icon: {
                        Image(systemName: tip.symbol).foregroundStyle(tip.good ? Color.green : Color.orange)
                    }
                }
            }
            card("Chi ha consumato oggi a batteria") {
                if data.topApps.isEmpty { empty } else { appsChart }
                if !data.closed.isEmpty {
                    Text("Chiuse da Flux: " + data.closed.joined(separator: ", ") + ".")
                        .font(.caption).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Text("Sono stime: per le app conta solo il processore, non lo schermo.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private var empty: some View {
        Text("Sto raccogliendo i dati: torna tra un po'.").font(.callout).foregroundStyle(.secondary)
    }

    private var levelChart: some View {
        Chart {
            RectangleMark(yStart: .value("Da", 20), yEnd: .value("A", 90))
                .foregroundStyle(Color.green.opacity(0.1))
            ForEach(data.points) { p in
                AreaMark(x: .value("Ora", p.t), y: .value("Carica", p.level), series: .value("Tratto", p.segment))
                    .foregroundStyle((p.plugged ? Color.green : Color.blue).opacity(0.12))
                LineMark(x: .value("Ora", p.t), y: .value("Carica", p.level), series: .value("Tratto", p.segment))
                    .foregroundStyle(p.plugged ? Color.green : Color.blue)
                    .lineStyle(StrokeStyle(lineWidth: 2.5))
            }
        }
        .chartYScale(domain: 0...100)
        .chartYAxis {
            AxisMarks(values: [0, 20, 50, 90, 100]) { value in
                AxisGridLine()
                AxisValueLabel { Text("\(value.as(Int.self) ?? 0)%") }
            }
        }
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { value in
                AxisGridLine()
                AxisValueLabel {
                    if let date = value.as(Date.self) {
                        Text(date.formatted(.dateTime.hour().minute().locale(Self.italian)))
                    }
                }
            }
        }
        .frame(height: 140)
    }

    private var appsChart: some View {
        let apps = data.topApps
        let top = max(apps.map(\.percent).max() ?? 1, 0.01)
        return VStack(spacing: 7) {
            ForEach(apps) { app in
                HStack(spacing: 8) {
                    Text(app.name).lineLimit(1).frame(width: 140, alignment: .leading)
                    GeometryReader { space in
                        Capsule().fill(Color.accentColor)
                            .frame(width: max(6, space.size.width * app.percent / top))
                    }
                    .frame(height: 8)
                    Text("\(short(app.percent))%").monospacedDigit().foregroundStyle(.secondary)
                        .frame(width: 46, alignment: .trailing)
                }
                .font(.callout)
            }
        }
    }

    private func number(_ title: String, _ value: String, _ color: Color) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.system(size: 22, weight: .bold, design: .rounded)).foregroundStyle(color)
            Text(title).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12))
    }

    private func card<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12))
    }
}
