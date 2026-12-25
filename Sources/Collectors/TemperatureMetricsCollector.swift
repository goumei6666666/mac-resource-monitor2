import Foundation

/// Read-only Apple Silicon thermal sensor collector using `IOHIDEventSystemClient` (F-1.1, F-1.2, F-6.1).
public final class TemperatureMetricsCollector {
    private static let appleVendorUsagePage = 0xFF00
    private static let temperatureSensorUsage = 0x0005
    private static let temperatureEventType: Int64 = 15

    private let bridge: IOHIDEventBridge
    private let thermalClient: IOHIDEventBridge.ClientRef?

    init(bridge: IOHIDEventBridge) {
        self.bridge = bridge
        self.thermalClient = bridge.makeMatchingClient(
            usagePage: Self.appleVendorUsagePage,
            usage: Self.temperatureSensorUsage
        )
    }

    public convenience init() {
        self.init(bridge: IOHIDEventBridge())
    }

    public func collectMaxCelsius() -> Double? {
        guard let thermalClient else {
            return nil
        }
        let readings = bridge.scalarReadings(
            from: thermalClient,
            eventType: Self.temperatureEventType
        )
        return Self.maximumValidTemperature(from: readings)
    }

    static func maximumValidTemperature(from readings: [Double]) -> Double? {
        readings
            .filter { $0.isFinite && $0 > 1.0 && $0 < 130.0 }
            .max()
    }
}
