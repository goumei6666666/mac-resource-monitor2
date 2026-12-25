import Foundation

/// A single point-in-time read-only capture of system resources, top processes,
/// physical/environmental sensors, and the monitor app's own load (F-1.1).
public struct SystemSnapshot: Sendable, Equatable {
    public let timestamp: Date
    public let resources: ResourceMetrics
    public let topCpuProcesses: [ProcessEntry]
    public let topMemProcesses: [ProcessEntry]
    public let sensors: SensorMetrics
    public let selfLoad: SelfMetrics

    public init(
        timestamp: Date,
        resources: ResourceMetrics,
        topCpuProcesses: [ProcessEntry],
        topMemProcesses: [ProcessEntry],
        sensors: SensorMetrics,
        selfLoad: SelfMetrics
    ) {
        self.timestamp = timestamp
        self.resources = resources
        self.topCpuProcesses = topCpuProcesses
        self.topMemProcesses = topMemProcesses
        self.sensors = sensors
        self.selfLoad = selfLoad
    }
}
