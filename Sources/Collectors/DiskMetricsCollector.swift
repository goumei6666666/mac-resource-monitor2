import Foundation
import IOKit

/// Read-only disk I/O throughput collector via IOKit `IOBlockStorageDriver` (F-1.2, F-6.1).
public struct DiskMetricsCollector: Sendable {
    public struct Sample: Sendable, Equatable {
        public let readBps: Double
        public let writeBps: Double
        public let usedBytes: Double?
        public let totalBytes: Double?
    }

    private var previousReadBytes: UInt64
    private var previousWriteBytes: UInt64
    private var previousTimestamp: Date

    public init(now: Date = Date()) {
        let initial = Self.readTotalBytes()
        self.previousReadBytes = initial.read
        self.previousWriteBytes = initial.write
        self.previousTimestamp = now
    }

    public mutating func collect(at now: Date) -> Sample {
        let current = Self.readTotalBytes()
        let elapsed = now.timeIntervalSince(previousTimestamp)

        defer {
            previousReadBytes = current.read
            previousWriteBytes = current.write
            previousTimestamp = now
        }

        let capacity = Self.readRootVolumeCapacity()

        guard elapsed > 0.05 else {
            return Sample(
                readBps: 0.0,
                writeBps: 0.0,
                usedBytes: capacity.used,
                totalBytes: capacity.total
            )
        }

        let deltaRead = current.read >= previousReadBytes ? (current.read - previousReadBytes) : 0
        let deltaWrite = current.write >= previousWriteBytes ? (current.write - previousWriteBytes) : 0

        return Sample(
            readBps: Double(deltaRead) / elapsed,
            writeBps: Double(deltaWrite) / elapsed,
            usedBytes: capacity.used,
            totalBytes: capacity.total
        )
    }

    private static func readRootVolumeCapacity() -> (used: Double?, total: Double?) {
        let rootURL = URL(fileURLWithPath: "/")
        guard let values = try? rootURL.resourceValues(forKeys: [
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeAvailableCapacityKey
        ]),
        let totalInt = values.volumeTotalCapacity,
        totalInt > 0 else {
            return (nil, nil)
        }

        let total = Double(totalInt)
        let available: Double?
        if let important = values.volumeAvailableCapacityForImportantUsage, important >= 0 {
            available = Double(important)
        } else if let standard = values.volumeAvailableCapacity, standard >= 0 {
            available = Double(standard)
        } else {
            available = nil
        }

        guard let available else {
            return (nil, total)
        }
        return (max(0.0, total - available), total)
    }

    private static func readTotalBytes() -> (read: UInt64, write: UInt64) {
        var iterator: io_iterator_t = 0
        guard let matching = IOServiceMatching("IOBlockStorageDriver"),
              IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS else {
            return (0, 0)
        }
        defer { IOObjectRelease(iterator) }

        var totalRead: UInt64 = 0
        var totalWrite: UInt64 = 0
        var service = IOIteratorNext(iterator)

        while service != 0 {
            defer {
                IOObjectRelease(service)
                service = IOIteratorNext(iterator)
            }
            if let stats = IORegistryEntryCreateCFProperty(
                service,
                "Statistics" as CFString,
                kCFAllocatorDefault,
                0
            )?.takeRetainedValue() as? [String: Any] {
                if let readVal = stats["Bytes (Read)"] as? NSNumber {
                    totalRead &+= readVal.uint64Value
                }
                if let writeVal = stats["Bytes (Write)"] as? NSNumber {
                    totalWrite &+= writeVal.uint64Value
                }
            }
        }
        return (totalRead, totalWrite)
    }
}
