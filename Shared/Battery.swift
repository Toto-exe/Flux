import Foundation
import IOKit.ps

struct BatteryInfo {
    var level: Int
    var plugged: Bool
    var charging: Bool
    /// La stima di macOS, solo a batteria.
    var minutesLeft: Int? = nil
    /// Potenza dell'alimentatore collegato, se il Mac la comunica.
    var watts: Int? = nil

    /// Watt da mostrare quando è collegato.
    var chargeWatts: Int? { plugged ? watts.flatMap { $0 > 0 ? $0 : nil } : nil }

    /// Sotto i 60 W è lenta, poi si dice a quanti W carica; da 90 in su (quello da 96 W, ne arrivano circa 94) restano le ore se stacchi.
    /// Caricatore da almeno 60 W: l'energia basta, il risparmio energetico non serve.
    var fast: Bool { (chargeWatts ?? 0) >= 60 }

    static func chargeLabel(_ watts: Int, estimate: String) -> String {
        watts < 60 ? "Carica lenta" : watts < 90 ? "Carica a \(watts) W" : estimate.isEmpty ? "\(watts) W" : "\(estimate) - \(watts) W"
    }

    static func read() -> BatteryInfo? {
        guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef]
        else { return nil }

        for source in list {
            guard let d = IOPSGetPowerSourceDescription(blob, source)?.takeUnretainedValue() as? [String: Any],
                  d[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                  let current = d[kIOPSCurrentCapacityKey] as? Int,
                  let max = d[kIOPSMaxCapacityKey] as? Int, max > 0
            else { continue }

            let plugged = d[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue
            let seconds = IOPSGetTimeRemainingEstimate()
            let adapter = IOPSCopyExternalPowerAdapterDetails()?.takeRetainedValue() as? [String: Any]
            return BatteryInfo(
                level: current * 100 / max,
                plugged: plugged,
                charging: d[kIOPSIsChargingKey] as? Bool ?? false,
                minutesLeft: !plugged && seconds > 0 ? Int(seconds / 60) : nil,
                watts: adapter?[kIOPSPowerAdapterWattsKey] as? Int)
        }
        return nil
    }
}
