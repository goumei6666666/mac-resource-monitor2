import Foundation
import NotchMonitorCore

/// Unified read-only snapshot collector assembling internal resources, top processes,
/// physical/environmental sensors, and self-load into a single `SystemSnapshot` (F-1.1, F-6.1, F-8.1).
public final class SystemSnapshotCollector: SnapshotProviding {
    private var cpuCollector: CPUMetricsCollector
    private let memoryCollector: MemoryMetricsCollector
    private let gpuCollector: GPUMetricsCollector
    private var diskCollector: DiskMetricsCollector
    private var networkCollector: NetworkMetricsCollector
    private let batteryCollector: BatteryMetricsCollector
    private var processCollector: ProcessMetricsCollector
    private var selfCollector: SelfMetricsCollector

    private let hidBridge: IOHIDEventBridge
    private let temperatureCollector: TemperatureMetricsCollector
    private let sensorCollector: SensorMetricsCollector

    public init(now: Date = Date()) {
        self.cpuCollector = CPUMetricsCollector()
        self.memoryCollector = MemoryMetricsCollector()
        self.gpuCollector = GPUMetricsCollector()
        self.diskCollector = DiskMetricsCollector(now: now)
        self.networkCollector = NetworkMetricsCollector(now: now)
        self.batteryCollector = BatteryMetricsCollector()
        self.processCollector = ProcessMetricsCollector(limit: 5, now: now)
        self.selfCollector = SelfMetricsCollector(now: now)

        let bridge = IOHIDEventBridge()
        self.hidBridge = bridge
        self.temperatureCollector = TemperatureMetricsCollector(bridge: bridge)
        self.sensorCollector = SensorMetricsCollector(bridge: bridge)
    }

    /// Performs a single Read-Only passive sensor availability probe (F-2.5, F-6.1).
    public func probeSensorAvailability() -> SensorAvailability {
        sensorCollector.probeAvailability()
    }

    public func nextSnapshot(at timestamp: Date = Date()) -> SystemSnapshot {
        nextSnapshot(at: timestamp, profile: .full)
    }

    /// Collects a snapshot according to the active `CollectionProfile`, skipping disabled
    /// or paused heavy modules while keeping alert-critical metrics active (F-7.1〜F-7.4, F-2.5).
    public func nextSnapshot(at timestamp: Date, profile: CollectionProfile) -> SystemSnapshot {
        let cpu = cpuCollector.collect()
        let memory = memoryCollector.collect()
        let gpu = profile.collectGPU ? gpuCollector.collect() : nil
        let disk = profile.collectDisk
            ? diskCollector.collect(at: timestamp)
            : DiskMetricsCollector.Sample(readBps: 0.0, writeBps: 0.0, usedBytes: nil, totalBytes: nil)
        let net = profile.collectNetwork
            ? networkCollector.collect(at: timestamp)
            : NetworkMetricsCollector.Sample(inBps: 0.0, outBps: 0.0, primaryInterface: nil)
        let battery = batteryCollector.collect()
        let tempMax = temperatureCollector.collectMaxCelsius()
        let processes = profile.collectProcesses
            ? processCollector.collect(at: timestamp)
            : ProcessMetricsCollector.Sample(topCpu: [], topMemory: [])
        let sensors = profile.collectSensors
            ? sensorCollector.collect(availability: profile.sensorAvailability)
            : SensorMetrics(
                accelerometer: nil,
                gyroscope: nil,
                ambientLightLux: nil,
                screenBrightness: nil,
                hingeAngleDeg: nil
            )
        let selfLoad = selfCollector.collect(at: timestamp)

        let resources = ResourceMetrics(
            cpuTotal: cpu.total,
            cpuUser: cpu.user,
            cpuSystem: cpu.system,
            cpuCores: cpu.cores,
            performanceCoreCount: cpu.performanceCoreCount,
            gpuUsage: gpu,
            memoryUsedRatio: memory.usedRatio,
            memoryPressure: memory.pressure,
            swapUsedBytes: memory.swapUsedBytes,
            diskReadBps: disk.readBps,
            diskWriteBps: disk.writeBps,
            diskUsedBytes: disk.usedBytes,
            diskTotalBytes: disk.totalBytes,
            netInBps: net.inBps,
            netOutBps: net.outBps,
            networkInterface: net.primaryInterface,
            uptimeSeconds: ProcessInfo.processInfo.systemUptime,
            temperatureMax: tempMax,
            batteryPercent: battery.percent,
            isCharging: battery.isCharging
        )

        return SystemSnapshot(
            timestamp: timestamp,
            resources: resources,
            topCpuProcesses: processes.topCpu,
            topMemProcesses: processes.topMemory,
            sensors: sensors,
            selfLoad: selfLoad
        )
    }
}
