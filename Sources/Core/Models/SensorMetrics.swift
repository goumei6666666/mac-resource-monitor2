import Foundation

/// Three-axis sensor reading used for accelerometer and gyroscope values.
public struct Vector3: Sendable, Equatable {
    public let x: Double
    public let y: Double
    public let z: Double

    public init(x: Double, y: Double, z: Double) {
        self.x = x
        self.y = y
        self.z = z
    }
}

/// Physical and environmental sensor readings for M2 MacBook Air (F-2.1, F-2.2, F-2.3).
/// Optional fields distinguish missing/unavailable sensors from measured zero.
public struct SensorMetrics: Sendable, Equatable {
    /// 3-axis acceleration vector (g).
    public let accelerometer: Vector3?
    /// 3-axis angular velocity vector (deg/s or rad/s depending on collector).
    public let gyroscope: Vector3?
    /// Ambient light sensor illuminance in lux.
    public let ambientLightLux: Double?
    /// Current display brightness in `0.0...1.0`, paired with ambient light (F-2.2).
    public let screenBrightness: Double?
    /// Display lid hinge opening angle in degrees.
    public let hingeAngleDeg: Double?

    public init(
        accelerometer: Vector3?,
        gyroscope: Vector3?,
        ambientLightLux: Double?,
        screenBrightness: Double? = nil,
        hingeAngleDeg: Double?
    ) {
        self.accelerometer = accelerometer
        self.gyroscope = gyroscope
        self.ambientLightLux = ambientLightLux
        self.screenBrightness = screenBrightness
        self.hingeAngleDeg = hingeAngleDeg
    }
}
