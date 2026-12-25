import Foundation

/// Self-monitoring resource load for the monitor app itself (F-7.5).
public struct SelfMetrics: Sendable, Equatable {
    /// App CPU utilization percentage.
    public let cpuPercent: Double
    /// App resident memory footprint in bytes.
    public let memoryBytes: Double

    public init(cpuPercent: Double, memoryBytes: Double) {
        self.cpuPercent = cpuPercent
        self.memoryBytes = memoryBytes
    }
}
