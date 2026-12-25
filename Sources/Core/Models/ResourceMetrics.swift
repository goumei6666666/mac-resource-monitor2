import Foundation

/// Memory pressure level reported by the OS.
public enum MemoryPressure: String, Sendable, Equatable, Hashable, CaseIterable {
    case normal = "Normal"
    case warning = "Warning"
    case critical = "Critical"
}

/// Core hardware and OS resource metrics captured in a single snapshot (F-1.1, F-1.2).
/// Optional fields distinguish unavailable/missing sensor readings from measured zero.
public struct ResourceMetrics: Sendable, Equatable {
    /// Total CPU usage percentage in `0.0...100.0`.
    public let cpuTotal: Double
    /// User-space CPU usage percentage in `0.0...100.0`.
    public let cpuUser: Double
    /// Kernel/system CPU usage percentage in `0.0...100.0`.
    public let cpuSystem: Double
    /// Per-core CPU usage percentages in `0.0...100.0` (M2 MacBook Air: 4 P-cores + 4 E-cores).
    public let cpuCores: [Double]
    /// Number of performance cores at the head of `cpuCores` (default 4 for M2 MacBook Air).
    public let performanceCoreCount: Int
    /// GPU utilization percentage in `0.0...100.0`, or `nil` when unavailable.
    public let gpuUsage: Double?
    /// Memory usage ratio in `0.0...1.0` (for example `0.62` represents 62%).
    public let memoryUsedRatio: Double
    /// Current memory pressure state.
    public let memoryPressure: MemoryPressure
    /// Swap usage in bytes.
    public let swapUsedBytes: Double
    /// Disk read throughput in bytes per second.
    public let diskReadBps: Double
    /// Disk write throughput in bytes per second.
    public let diskWriteBps: Double
    /// Root volume used storage in bytes, or `nil` when unavailable.
    public let diskUsedBytes: Double?
    /// Root volume total capacity in bytes, or `nil` when unavailable.
    public let diskTotalBytes: Double?
    /// Network receive throughput in bytes per second.
    public let netInBps: Double
    /// Network transmit throughput in bytes per second.
    public let netOutBps: Double
    /// Primary active non-loopback network interface name (e.g. `en0`), or `nil` if disconnected.
    public let networkInterface: String?
    /// System uptime in seconds, or `nil` when unavailable.
    public let uptimeSeconds: TimeInterval?
    /// Maximum thermal sensor reading in degrees Celsius, or `nil` when unavailable.
    public let temperatureMax: Double?
    /// Battery charge percentage in `0.0...100.0`, or `nil` when unavailable.
    public let batteryPercent: Double?
    /// Whether the battery is currently charging or connected to external power.
    public let isCharging: Bool

    public init(
        cpuTotal: Double,
        cpuUser: Double,
        cpuSystem: Double,
        cpuCores: [Double],
        performanceCoreCount: Int = 4,
        gpuUsage: Double?,
        memoryUsedRatio: Double,
        memoryPressure: MemoryPressure,
        swapUsedBytes: Double,
        diskReadBps: Double,
        diskWriteBps: Double,
        diskUsedBytes: Double? = nil,
        diskTotalBytes: Double? = nil,
        netInBps: Double,
        netOutBps: Double,
        networkInterface: String? = nil,
        uptimeSeconds: TimeInterval? = nil,
        temperatureMax: Double?,
        batteryPercent: Double?,
        isCharging: Bool
    ) {
        self.cpuTotal = cpuTotal
        self.cpuUser = cpuUser
        self.cpuSystem = cpuSystem
        self.cpuCores = cpuCores
        self.performanceCoreCount = max(0, min(performanceCoreCount, cpuCores.count))
        self.gpuUsage = gpuUsage
        self.memoryUsedRatio = memoryUsedRatio
        self.memoryPressure = memoryPressure
        self.swapUsedBytes = swapUsedBytes
        self.diskReadBps = diskReadBps
        self.diskWriteBps = diskWriteBps
        self.diskUsedBytes = diskUsedBytes
        self.diskTotalBytes = diskTotalBytes
        self.netInBps = netInBps
        self.netOutBps = netOutBps
        self.networkInterface = networkInterface
        self.uptimeSeconds = uptimeSeconds
        self.temperatureMax = temperatureMax
        self.batteryPercent = batteryPercent
        self.isCharging = isCharging
    }

    /// Idle CPU usage percentage in `0.0...100.0`.
    public var cpuIdle: Double {
        guard cpuTotal.isFinite else { return 0.0 }
        return min(max(100.0 - cpuTotal, 0.0), 100.0)
    }

    /// Storage usage ratio in `0.0...1.0`, or `nil` when capacity is unavailable.
    public var diskUsedRatio: Double? {
        guard let used = diskUsedBytes,
              let total = diskTotalBytes,
              used.isFinite, total.isFinite,
              total > 0, used >= 0 else {
            return nil
        }
        return min(max(used / total, 0.0), 1.0)
    }

    /// Memory usage expressed as a percentage (`0.0...100.0`).
    public var memoryUsedPercent: Double {
        memoryUsedRatio * 100.0
    }

    /// Performance-core utilization slice.
    public var performanceCores: ArraySlice<Double> {
        cpuCores.prefix(performanceCoreCount)
    }

    /// Efficiency-core utilization slice.
    public var efficiencyCores: ArraySlice<Double> {
        cpuCores.dropFirst(performanceCoreCount)
    }
}
