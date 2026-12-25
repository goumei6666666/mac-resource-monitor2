import Foundation

/// A single entry in the top CPU or top memory process ranking (F-1.3).
public struct ProcessEntry: Identifiable, Sendable, Equatable {
    public var id: Int32 { pid }
    public let pid: Int32
    public let name: String
    public let cpuPercent: Double
    public let memoryBytes: Double

    public init(
        pid: Int32,
        name: String,
        cpuPercent: Double,
        memoryBytes: Double
    ) {
        self.pid = pid
        self.name = name
        self.cpuPercent = cpuPercent
        self.memoryBytes = memoryBytes
    }
}
