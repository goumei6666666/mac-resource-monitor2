import Foundation
import IOKit

/// Read-only Apple Silicon GPU utilization collector via IOKit `IOAccelerator` (F-1.1, F-1.2, F-6.1).
public struct GPUMetricsCollector: Sendable {
    public init() {}

    public func collect() -> Double? {
        var iterator: io_iterator_t = 0
        guard let matching = IOServiceMatching("IOAccelerator"),
              IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS else {
            return nil
        }
        defer { IOObjectRelease(iterator) }

        var service = IOIteratorNext(iterator)
        while service != 0 {
            defer {
                IOObjectRelease(service)
                service = IOIteratorNext(iterator)
            }
            if let stats = IORegistryEntryCreateCFProperty(
                service,
                "PerformanceStatistics" as CFString,
                kCFAllocatorDefault,
                0
            )?.takeRetainedValue() as? [String: Any],
               let utilization = Self.parseUtilization(from: stats) {
                return utilization
            }
        }
        return nil
    }

    static func parseUtilization(from stats: [String: Any]) -> Double? {
        for key in ["Device Utilization %", "Renderer Utilization %"] {
            if let number = stats[key] as? NSNumber {
                let value = number.doubleValue
                if value.isFinite, value >= 0.0 {
                    return min(value, 100.0)
                }
            }
        }
        return nil
    }
}
