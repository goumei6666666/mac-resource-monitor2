import Darwin
import Foundation
import NotchMonitorCore

/// Read-only top CPU and memory process ranking collector using `libproc` (F-1.3, F-6.1).
public struct ProcessMetricsCollector: Sendable {
    public struct Sample: Sendable, Equatable {
        public let topCpu: [ProcessEntry]
        public let topMemory: [ProcessEntry]
    }

    private let limit: Int
    private let timebaseNumer: UInt64
    private let timebaseDenom: UInt64
    private var previousCpuTicks: [Int32: UInt64] = [:]
    private var previousTimestamp: Date

    public init(limit: Int = 5, now: Date = Date()) {
        self.limit = max(1, limit)
        var timebase = mach_timebase_info_data_t()
        mach_timebase_info(&timebase)
        self.timebaseNumer = UInt64(max(timebase.numer, 1))
        self.timebaseDenom = UInt64(max(timebase.denom, 1))
        self.previousTimestamp = now
        self.previousCpuTicks = Self.readBaselineCpuTicks()
    }

    public mutating func collect(at now: Date) -> Sample {
        let elapsedSeconds = now.timeIntervalSince(previousTimestamp)
        let pids = Self.listAllPids()

        var nextCpuTicks: [Int32: UInt64] = [:]
        nextCpuTicks.reserveCapacity(pids.count)

        var entries: [ProcessEntry] = []
        entries.reserveCapacity(pids.count)

        for pid in pids where pid > 0 {
            var taskInfo = proc_taskinfo()
            let expectedSize = Int32(MemoryLayout<proc_taskinfo>.size)
            let actualSize = proc_pidinfo(pid, PROC_PIDTASKINFO, 0, &taskInfo, expectedSize)
            guard actualSize == expectedSize else {
                continue
            }

            let totalTicks = taskInfo.pti_total_user &+ taskInfo.pti_total_system
            nextCpuTicks[pid] = totalTicks

            let cpuPercent: Double
            if elapsedSeconds > 0.05,
               let prevTicks = previousCpuTicks[pid],
               totalTicks >= prevTicks {
                let deltaTicks = totalTicks - prevTicks
                let deltaNanos = (Double(deltaTicks) * Double(timebaseNumer)) / Double(timebaseDenom)
                let deltaSeconds = deltaNanos / 1_000_000_000.0
                cpuPercent = max(0.0, (deltaSeconds / elapsedSeconds) * 100.0)
            } else {
                cpuPercent = 0.0
            }

            let memoryBytes = Self.readMemoryBytes(pid: pid, fallbackResident: taskInfo.pti_resident_size)
            let name = Self.readProcessName(pid: pid)

            entries.append(
                ProcessEntry(
                    pid: pid,
                    name: name,
                    cpuPercent: cpuPercent,
                    memoryBytes: memoryBytes
                )
            )
        }

        previousCpuTicks = nextCpuTicks
        previousTimestamp = now

        let topCpu = Array(
            entries
                .sorted { lhs, rhs in
                    if lhs.cpuPercent != rhs.cpuPercent {
                        return lhs.cpuPercent > rhs.cpuPercent
                    }
                    return lhs.memoryBytes > rhs.memoryBytes
                }
                .prefix(limit)
        )

        let topMemory = Array(
            entries
                .sorted { lhs, rhs in
                    if lhs.memoryBytes != rhs.memoryBytes {
                        return lhs.memoryBytes > rhs.memoryBytes
                    }
                    return lhs.cpuPercent > rhs.cpuPercent
                }
                .prefix(limit)
        )

        return Sample(topCpu: topCpu, topMemory: topMemory)
    }

    private static func readBaselineCpuTicks() -> [Int32: UInt64] {
        var baseline: [Int32: UInt64] = [:]
        let pids = listAllPids()
        baseline.reserveCapacity(pids.count)
        for pid in pids where pid > 0 {
            var taskInfo = proc_taskinfo()
            let expectedSize = Int32(MemoryLayout<proc_taskinfo>.size)
            if proc_pidinfo(pid, PROC_PIDTASKINFO, 0, &taskInfo, expectedSize) == expectedSize {
                baseline[pid] = taskInfo.pti_total_user &+ taskInfo.pti_total_system
            }
        }
        return baseline
    }

    private static func listAllPids() -> [Int32] {
        let initialBytes = proc_listallpids(nil, 0)
        guard initialBytes > 0 else {
            return []
        }
        let capacity = Int(initialBytes) + 64
        var pids = [Int32](repeating: 0, count: capacity)
        let bufferSize = Int32(capacity * MemoryLayout<Int32>.stride)
        let returnedCount = pids.withUnsafeMutableBytes { rawBuffer in
            proc_listallpids(rawBuffer.baseAddress, bufferSize)
        }
        guard returnedCount > 0 else {
            return []
        }
        return Array(pids.prefix(Int(returnedCount)))
    }

    private static func readMemoryBytes(pid: Int32, fallbackResident: UInt64) -> Double {
        var rusage = rusage_info_v4()
        let result = withUnsafeMutablePointer(to: &rusage) { pointer in
            pointer.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { rebound in
                proc_pid_rusage(pid, RUSAGE_INFO_V4, rebound)
            }
        }
        if result == 0 && rusage.ri_phys_footprint > 0 {
            return Double(rusage.ri_phys_footprint)
        }
        return Double(fallbackResident)
    }

    private static func readProcessName(pid: Int32) -> String {
        // proc_pidpath gives full executable name without the 15-char proc_name truncation.
        var pathBuffer = [CChar](repeating: 0, count: Int(MAXPATHLEN) * 4)
        let pathLen = proc_pidpath(pid, &pathBuffer, UInt32(pathBuffer.count))
        if pathLen > 0 {
            let fullPath = pathBuffer.withUnsafeBufferPointer { buf in
                String(cString: buf.baseAddress!)
            }
            let lastComponent = (fullPath as NSString).lastPathComponent
            if !lastComponent.isEmpty {
                return lastComponent
            }
        }

        var nameBuffer = [CChar](repeating: 0, count: 256)
        let nameLen = proc_name(pid, &nameBuffer, UInt32(nameBuffer.count))
        if nameLen > 0 {
            return nameBuffer.withUnsafeBufferPointer { buf in
                String(cString: buf.baseAddress!)
            }
        }

        return "pid \(pid)"
    }
}
