import Darwin
import Foundation
import NotchMonitorCore

/// Read-only self-load collector measuring NotchMonitor's own CPU and memory footprint (F-7.5, F-6.1).
public struct SelfMetricsCollector: Sendable {
    private var previousCpuSeconds: Double
    private var previousTimestamp: Date

    public init(now: Date = Date()) {
        self.previousCpuSeconds = Self.readProcessCpuSeconds()
        self.previousTimestamp = now
    }

    public mutating func collect(at now: Date) -> SelfMetrics {
        let currentCpuSeconds = Self.readProcessCpuSeconds()
        let elapsed = now.timeIntervalSince(previousTimestamp)

        defer {
            previousCpuSeconds = currentCpuSeconds
            previousTimestamp = now
        }

        let cpuPercent: Double
        if elapsed > 0.05 && currentCpuSeconds >= previousCpuSeconds {
            cpuPercent = max(0.0, ((currentCpuSeconds - previousCpuSeconds) / elapsed) * 100.0)
        } else {
            cpuPercent = 0.0
        }

        return SelfMetrics(
            cpuPercent: cpuPercent,
            memoryBytes: Self.readPhysicalFootprintBytes()
        )
    }

    private static func readPhysicalFootprintBytes() -> Double {
        var vmInfo = task_vm_info_data_t()
        var count = mach_msg_type_number_t(
            MemoryLayout<task_vm_info_data_t>.stride / MemoryLayout<natural_t>.stride
        )
        let result = withUnsafeMutablePointer(to: &vmInfo) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPointer in
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), intPointer, &count)
            }
        }
        guard result == KERN_SUCCESS else {
            return 0.0
        }
        return Double(vmInfo.phys_footprint)
    }

    private static func readProcessCpuSeconds() -> Double {
        var basicInfo = mach_task_basic_info()
        var basicCount = mach_msg_type_number_t(
            MemoryLayout<mach_task_basic_info>.stride / MemoryLayout<natural_t>.stride
        )
        let basicResult = withUnsafeMutablePointer(to: &basicInfo) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(basicCount)) { intPointer in
                task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), intPointer, &basicCount)
            }
        }

        var threadTimes = task_thread_times_info()
        var threadCount = mach_msg_type_number_t(
            MemoryLayout<task_thread_times_info>.stride / MemoryLayout<natural_t>.stride
        )
        let threadResult = withUnsafeMutablePointer(to: &threadTimes) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(threadCount)) { intPointer in
                task_info(mach_task_self_, task_flavor_t(TASK_THREAD_TIMES_INFO), intPointer, &threadCount)
            }
        }

        var totalSeconds = 0.0
        if basicResult == KERN_SUCCESS {
            totalSeconds += timeValueToSeconds(basicInfo.user_time)
            totalSeconds += timeValueToSeconds(basicInfo.system_time)
        }
        if threadResult == KERN_SUCCESS {
            totalSeconds += timeValueToSeconds(threadTimes.user_time)
            totalSeconds += timeValueToSeconds(threadTimes.system_time)
        }
        return totalSeconds
    }

    private static func timeValueToSeconds(_ tv: time_value_t) -> Double {
        Double(tv.seconds) + Double(tv.microseconds) / 1_000_000.0
    }
}
