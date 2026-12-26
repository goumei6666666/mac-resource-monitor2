import CoreGraphics
import Darwin
import Foundation
import IOKit
import IOKit.hid
import NotchMonitorCore

/// Read-only physical and environmental sensor collector for M2 MacBook Air (F-2.1, F-2.2, F-2.3, F-6.1).
/// - Ambient light (F-2.2): `IOHIDEventSystemClient` AppleVendor ALS (`0xFF00 / 0x0004`)
/// - Display brightness (F-2.2): `DisplayServicesGetBrightness` (read-only)
/// - Lid/Hinge angle (F-2.3): `IOHIDManager` Sensor Orientation (`0x0020 / 0x008A`) feature report read
/// - Accelerometer & Gyroscope (F-2.1): passive read-only HID event query only (never writes activation settings)
public final class SensorMetricsCollector {
    private static let appleVendorUsagePage = 0xFF00
    private static let alsUsage = 0x0004
    private static let accelUsage = 0x0003
    private static let gyroUsage = 0x0009
    private static let sensorUsagePage = 0x0020
    private static let lidOrientationUsage = 0x008A

    private static let alsEventType: Int64 = 12
    private static let accelEventType: Int64 = 13
    private static let gyroEventType: Int64 = 20

    private typealias FnDisplayServicesGetBrightness = @convention(c) (UInt32, UnsafeMutablePointer<Float>) -> Int32

    private let bridge: IOHIDEventBridge
    private let alsClient: IOHIDEventBridge.ClientRef?
    private let accelClient: IOHIDEventBridge.ClientRef?
    private let gyroClient: IOHIDEventBridge.ClientRef?

    private let lidManager: IOHIDManager?
    private let displayServicesHandle: UnsafeMutableRawPointer?
    private let getDisplayBrightness: FnDisplayServicesGetBrightness?

    init(bridge: IOHIDEventBridge) {
        self.bridge = bridge
        self.alsClient = bridge.makeMatchingClient(
            usagePage: Self.appleVendorUsagePage,
            usage: Self.alsUsage
        )
        self.accelClient = bridge.makeMatchingClient(
            usagePage: Self.appleVendorUsagePage,
            usage: Self.accelUsage
        )
        self.gyroClient = bridge.makeMatchingClient(
            usagePage: Self.appleVendorUsagePage,
            usage: Self.gyroUsage
        )

        let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        let matching: [String: Any] = [
            kIOHIDDeviceUsagePageKey as String: Self.sensorUsagePage,
            kIOHIDDeviceUsageKey as String: Self.lidOrientationUsage
        ]
        IOHIDManagerSetDeviceMatching(manager, matching as CFDictionary)
        if IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeNone)) == kIOReturnSuccess {
            self.lidManager = manager
        } else {
            self.lidManager = nil
        }

        let dsHandle = dlopen(
            "/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices",
            RTLD_NOW
        )
        self.displayServicesHandle = dsHandle
        if let dsHandle, let sym = dlsym(dsHandle, "DisplayServicesGetBrightness") {
            self.getDisplayBrightness = unsafeBitCast(sym, to: FnDisplayServicesGetBrightness.self)
        } else {
            self.getDisplayBrightness = nil
        }
    }

    public convenience init() {
        self.init(bridge: IOHIDEventBridge())
    }

    deinit {
        if let lidManager {
            IOHIDManagerClose(lidManager, IOOptionBits(kIOHIDOptionsTypeNone))
        }
        if let displayServicesHandle {
            dlclose(displayServicesHandle)
        }
    }

    public func collect() -> SensorMetrics {
        collect(availability: nil)
    }

    /// Collects only sensors marked available in `availability` (or all sensors when `nil`),
    /// skipping unsupported sensors to avoid redundant Read-Only HID queries (F-2.5, F-6.1).
    public func collect(availability: SensorAvailability?) -> SensorMetrics {
        let shouldReadAccel = availability?.accelerometer ?? true
        let shouldReadGyro = availability?.gyroscope ?? true
        let shouldReadALS = availability?.ambientLight ?? true
        let shouldReadBrightness = availability?.screenBrightness ?? true
        let shouldReadHinge = availability?.hingeAngle ?? true

        return SensorMetrics(
            accelerometer: shouldReadAccel ? readAccelerometer() : nil,
            gyroscope: shouldReadGyro ? readGyroscope() : nil,
            ambientLightLux: shouldReadALS ? readAmbientLightLux() : nil,
            screenBrightness: shouldReadBrightness ? readScreenBrightness() : nil,
            hingeAngleDeg: shouldReadHinge ? readLidAngleDegrees() : nil
        )
    }

    /// Performs a single Read-Only passive probe of every sensor to determine hardware availability (F-2.5, F-6.1).
    public func probeAvailability() -> SensorAvailability {
        let sample = collect(availability: nil)
        return SensorAvailability(
            ambientLight: sample.ambientLightLux != nil,
            screenBrightness: sample.screenBrightness != nil,
            hingeAngle: sample.hingeAngleDeg != nil,
            accelerometer: sample.accelerometer != nil,
            gyroscope: sample.gyroscope != nil
        )
    }

    private func readAmbientLightLux() -> Double? {
        guard let alsClient else {
            return nil
        }
        let readings = bridge.scalarReadings(from: alsClient, eventType: Self.alsEventType)
        guard let lux = readings.first, lux.isFinite, lux >= 0.0 else {
            return nil
        }
        return lux
    }

    private func readScreenBrightness() -> Double? {
        guard let getDisplayBrightness else {
            return nil
        }
        var brightness: Float = -1.0
        guard getDisplayBrightness(CGMainDisplayID(), &brightness) == 0,
              brightness.isFinite,
              brightness >= 0.0 else {
            return nil
        }
        return min(Double(brightness), 1.0)
    }

    private func readLidAngleDegrees() -> Double? {
        guard let lidManager,
              let devices = IOHIDManagerCopyDevices(lidManager) as? Set<IOHIDDevice> else {
            return nil
        }

        for device in devices {
            var report = [UInt8](repeating: 0, count: 8)
            var reportLength = report.count
            let result = IOHIDDeviceGetReport(
                device,
                kIOHIDReportTypeFeature,
                1,
                &report,
                &reportLength
            )
            if result == kIOReturnSuccess,
               let degrees = Self.parseLidAngleReport(Array(report.prefix(reportLength))) {
                return degrees
            }
        }
        return nil
    }

    private func readAccelerometer() -> Vector3? {
        guard let accelClient,
              let (x, y, z) = bridge.vector3Reading(from: accelClient, eventType: Self.accelEventType) else {
            return nil
        }
        return Vector3(x: x, y: y, z: z)
    }

    private func readGyroscope() -> Vector3? {
        guard let gyroClient,
              let (x, y, z) = bridge.vector3Reading(from: gyroClient, eventType: Self.gyroEventType) else {
            return nil
        }
        return Vector3(x: x, y: y, z: z)
    }

    static func parseLidAngleReport(_ bytes: [UInt8]) -> Double? {
        guard bytes.count >= 3 else {
            return nil
        }
        let rawAngle = UInt16(bytes[1]) | (UInt16(bytes[2]) << 8)
        let degrees = Double(rawAngle)
        guard degrees >= 0.0, degrees <= 360.0 else {
            return nil
        }
        return degrees
    }
}
