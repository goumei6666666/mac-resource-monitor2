import Foundation

/// Deterministic dummy snapshot generator for Step 1 UI and pipeline verification.
/// Produces realistic M2 MacBook Air metrics without calling any OS or hardware APIs.
public struct DummySnapshotGenerator: SnapshotProviding, Sendable {
    private var tick: Int = 0

    public init() {}

    public mutating func nextSnapshot(at timestamp: Date = Date()) -> SystemSnapshot {
        nextSnapshot(at: timestamp, profile: .full)
    }

    public mutating func nextSnapshot(at timestamp: Date, profile: CollectionProfile) -> SystemSnapshot {
        let t = Double(tick)
        tick += 1

        let cpuUser = clamp(18.0 + 11.0 * sin(t * 0.23) + 4.0 * cos(t * 0.51), min: 4.0, max: 72.0)
        let cpuSystem = clamp(6.0 + 3.0 * sin(t * 0.17 + 1.0), min: 2.0, max: 20.0)
        let cpuTotal = clamp(cpuUser + cpuSystem, min: 0.0, max: 100.0)

        let pCores: [Double] = (0..<4).map { index in
            let phase = Double(index) * 0.9
            return clamp(cpuTotal * 1.15 + 14.0 * sin(t * 0.35 + phase), min: 2.0, max: 100.0)
        }
        let eCores: [Double] = (0..<4).map { index in
            let phase = Double(index) * 1.1 + 2.0
            return clamp(cpuTotal * 0.65 + 8.0 * cos(t * 0.29 + phase), min: 1.0, max: 100.0)
        }

        let gpuUsage = clamp(12.0 + 9.0 * sin(t * 0.19 + 0.5), min: 0.0, max: 100.0)
        let memoryUsedRatio = clamp(0.62 + 0.04 * sin(t * 0.08), min: 0.20, max: 0.88)
        let memoryPressure: MemoryPressure = memoryUsedRatio > 0.80 ? .warning : .normal
        let swapUsedBytes = (0.20 + 0.05 * max(0.0, sin(t * 0.07))) * 1_073_741_824.0

        let diskReadBps = max(0.0, (12.0 + 8.0 * sin(t * 0.41)) * 1_048_576.0)
        let diskWriteBps = max(0.0, (4.0 + 3.0 * cos(t * 0.33)) * 1_048_576.0)
        let netInBps = max(0.0, (1.2 + 0.9 * sin(t * 0.27)) * 1_048_576.0)
        let netOutBps = max(0.0, (0.15 + 0.10 * cos(t * 0.31)) * 1_048_576.0)

        let temperatureMax = clamp(54.0 + 6.0 * sin(t * 0.13) + (cpuTotal - 24.0) * 0.18, min: 36.0, max: 88.0)
        let batteryPercent = clamp(84.0 - floor(t / 120.0), min: 25.0, max: 100.0)

        let resources = ResourceMetrics(
            cpuTotal: cpuTotal,
            cpuUser: cpuUser,
            cpuSystem: cpuSystem,
            cpuCores: pCores + eCores,
            performanceCoreCount: 4,
            gpuUsage: profile.collectGPU ? gpuUsage : nil,
            memoryUsedRatio: memoryUsedRatio,
            memoryPressure: memoryPressure,
            swapUsedBytes: swapUsedBytes,
            diskReadBps: profile.collectDisk ? diskReadBps : 0.0,
            diskWriteBps: profile.collectDisk ? diskWriteBps : 0.0,
            diskUsedBytes: profile.collectDisk ? 142.0 * 1_073_741_824.0 : nil,
            diskTotalBytes: profile.collectDisk ? 256.0 * 1_073_741_824.0 : nil,
            netInBps: profile.collectNetwork ? netInBps : 0.0,
            netOutBps: profile.collectNetwork ? netOutBps : 0.0,
            networkInterface: profile.collectNetwork ? "en0" : nil,
            uptimeSeconds: 18_720.0 + t,
            temperatureMax: temperatureMax,
            batteryPercent: batteryPercent,
            isCharging: false
        )

        let topCpuProcesses = profile.collectProcesses ? [
            ProcessEntry(pid: 101, name: "Xcode", cpuPercent: clamp(14.2 + 3.5 * sin(t * 0.3), min: 1.0, max: 60.0), memoryBytes: 1.35 * 1_073_741_824.0),
            ProcessEntry(pid: 102, name: "Safari", cpuPercent: clamp(4.8 + 1.8 * cos(t * 0.4), min: 0.5, max: 25.0), memoryBytes: 1.12 * 1_073_741_824.0),
            ProcessEntry(pid: 103, name: "WindowServer", cpuPercent: clamp(3.6 + 1.0 * sin(t * 0.5), min: 0.5, max: 20.0), memoryBytes: 1.44 * 1_073_741_824.0),
            ProcessEntry(pid: 104, name: "Terminal", cpuPercent: clamp(1.4 + 0.6 * cos(t * 0.25), min: 0.1, max: 10.0), memoryBytes: 0.28 * 1_073_741_824.0),
            ProcessEntry(pid: 105, name: "Finder", cpuPercent: clamp(0.8 + 0.3 * sin(t * 0.2), min: 0.1, max: 5.0), memoryBytes: 0.22 * 1_073_741_824.0)
        ] : []

        let topMemProcesses = profile.collectProcesses ? [
            ProcessEntry(pid: 103, name: "WindowServer", cpuPercent: 3.6, memoryBytes: (1.44 + 0.03 * sin(t * 0.1)) * 1_073_741_824.0),
            ProcessEntry(pid: 101, name: "Xcode", cpuPercent: 14.2, memoryBytes: (1.35 + 0.04 * cos(t * 0.12)) * 1_073_741_824.0),
            ProcessEntry(pid: 102, name: "Safari", cpuPercent: 4.8, memoryBytes: (1.12 + 0.02 * sin(t * 0.15)) * 1_073_741_824.0),
            ProcessEntry(pid: 106, name: "Slack", cpuPercent: 0.9, memoryBytes: 0.74 * 1_073_741_824.0),
            ProcessEntry(pid: 107, name: "Music", cpuPercent: 0.4, memoryBytes: 0.41 * 1_073_741_824.0)
        ] : []

        let availability = profile.sensorAvailability ?? .allAvailable
        let sensors = profile.collectSensors ? SensorMetrics(
            accelerometer: availability.accelerometer ? Vector3(
                x: 0.01 * sin(t * 0.5),
                y: -0.02 + 0.01 * cos(t * 0.4),
                z: 0.99
            ) : nil,
            gyroscope: availability.gyroscope ? Vector3(
                x: 0.05 * sin(t * 0.6),
                y: 0.10 * cos(t * 0.3),
                z: 0.02 * sin(t * 0.2)
            ) : nil,
            ambientLightLux: availability.ambientLight ? (240.0 + 12.0 * sin(t * 0.11)) : nil,
            screenBrightness: availability.screenBrightness ? 0.65 : nil,
            hingeAngleDeg: availability.hingeAngle ? (108.0 + 0.5 * sin(t * 0.09)) : nil
        ) : SensorMetrics(
            accelerometer: nil,
            gyroscope: nil,
            ambientLightLux: nil,
            screenBrightness: nil,
            hingeAngleDeg: nil
        )

        let selfLoad = SelfMetrics(
            cpuPercent: clamp(0.4 + 0.1 * sin(t * 0.4), min: 0.1, max: 1.5),
            memoryBytes: (28.0 + 0.5 * sin(t * 0.15)) * 1_048_576.0
        )

        return SystemSnapshot(
            timestamp: timestamp,
            resources: resources,
            topCpuProcesses: topCpuProcesses,
            topMemProcesses: topMemProcesses,
            sensors: sensors,
            selfLoad: selfLoad
        )
    }

    private func clamp(_ value: Double, min lower: Double, max upper: Double) -> Double {
        Swift.min(Swift.max(value, lower), upper)
    }
}
