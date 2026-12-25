import Darwin
import Foundation
import NotchMonitorCore

/// Read-only memory, swap, and memory-pressure collector using Darwin Mach and sysctl (F-1.1, F-1.2, F-6.1).
public struct MemoryMetricsCollector: Sendable {
    public struct Sample: Sendable, Equatable {
        public let usedRatio: Double
        public let pressure: MemoryPressure
        public let swapUsedBytes: Double
    }

    public init() {}

    public func collect() -> Sample {
        let totalMemory = Double(ProcessInfo.processInfo.physicalMemory)
        let usedBytes = readUsedMemoryBytes()
        let usedRatio: Double
        if totalMemory > 0 {
            usedRatio = min(max(usedBytes / totalMemory, 0.0), 1.0)
        } else {
            usedRatio = 0.0
        }

        return Sample(
            usedRatio: usedRatio,
            pressure: Self.parsePressureLevel(readPressureLevelRaw()),
            swapUsedBytes: readSwapUsedBytes()
        )
    }

    static func parsePressureLevel(_ rawLevel: Int32?) -> MemoryPressure {
        guard let rawLevel else {
            return .normal
        }
        switch rawLevel {
        case 4...:
            return .critical
        case 2, 3:
            return .warning
        default:
            return .normal
        }
    }

    private func readUsedMemoryBytes() -> Double {
        var vmStats = vm_statistics64()
        var count = mach_msg_type_number_t(
            MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride
        )
        let result = withUnsafeMutablePointer(to: &vmStats) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPointer in
                host_statistics64(mach_host_self(), HOST_VM_INFO64, intPointer, &count)
            }
        }
        guard result == KERN_SUCCESS else {
            return 0.0
        }

        var rawPageSize: vm_size_t = 0
        guard host_page_size(mach_host_self(), &rawPageSize) == KERN_SUCCESS, rawPageSize > 0 else {
            return 0.0
        }
        let pageSize = UInt64(rawPageSize)
        let internalPages = UInt64(vmStats.internal_page_count)
        let purgeablePages = UInt64(vmStats.purgeable_count)
        let appPages = internalPages > purgeablePages ? (internalPages - purgeablePages) : 0
        let wiredPages = UInt64(vmStats.wire_count)
        let compressedPages = UInt64(vmStats.compressor_page_count)

        return Double((appPages + wiredPages + compressedPages) * pageSize)
    }

    private func readSwapUsedBytes() -> Double {
        var swapUsage = xsw_usage()
        var size = MemoryLayout<xsw_usage>.size
        guard sysctlbyname("vm.swapusage", &swapUsage, &size, nil, 0) == 0 else {
            return 0.0
        }
        return Double(swapUsage.xsu_used)
    }

    private func readPressureLevelRaw() -> Int32? {
        var level: Int32 = 0
        var size = MemoryLayout<Int32>.size
        guard sysctlbyname("kern.memorystatus_vm_pressure_level", &level, &size, nil, 0) == 0 else {
            return nil
        }
        return level
    }
}
