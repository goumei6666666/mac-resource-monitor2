import Foundation
import IOKit.ps

/// Read-only battery and power-source collector via `IOPowerSources` (F-1.1, F-6.1).
public struct BatteryMetricsCollector: Sendable {
    public struct Sample: Sendable, Equatable {
        public let percent: Double?
        public let isCharging: Bool
    }

    public init() {}

    public func collect() -> Sample {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else {
            return Sample(percent: nil, isCharging: false)
        }

        for source in list {
            guard let description = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any] else {
                continue
            }

            if let type = description[kIOPSTypeKey as String] as? String,
               type != (kIOPSInternalBatteryType as String) {
                continue
            }

            let current = (description[kIOPSCurrentCapacityKey as String] as? NSNumber)?.doubleValue
            let maxCap = (description[kIOPSMaxCapacityKey as String] as? NSNumber)?.doubleValue
            let percent: Double?
            if let current, let maxCap, maxCap > 0 {
                percent = min(max((current / maxCap) * 100.0, 0.0), 100.0)
            } else if let current {
                percent = min(max(current, 0.0), 100.0)
            } else {
                percent = nil
            }

            let chargingFlag = (description[kIOPSIsChargingKey as String] as? Bool) ?? false
            let powerState = description[kIOPSPowerSourceStateKey as String] as? String
            let onExternalPower = powerState == (kIOPSACPowerValue as String)

            return Sample(
                percent: percent,
                isCharging: chargingFlag || onExternalPower
            )
        }

        return Sample(percent: nil, isCharging: false)
    }
}
