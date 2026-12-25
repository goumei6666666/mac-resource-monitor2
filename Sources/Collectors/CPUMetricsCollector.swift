import Darwin
import Foundation

/// Read-only CPU usage collector using Darwin Mach `host_processor_info` (F-1.1, F-1.2, F-6.1).
public struct CPUMetricsCollector: Sendable {
    public struct Sample: Sendable, Equatable {
        public let total: Double
        public let user: Double
        public let system: Double
        public let cores: [Double]
        public let performanceCoreCount: Int
    }

    struct CoreTicks: Sendable, Equatable {
        let user: UInt32
        let system: UInt32
        let idle: UInt32
        let nice: UInt32
    }

    private var previousTicks: [CoreTicks]
    private let performanceCoreCount: Int
    private let efficiencyCoreCount: Int

    public init() {
        let pCount = Self.sysctlInt("hw.perflevel0.physicalcpu") ?? 4
        let eCount = Self.sysctlInt("hw.perflevel1.physicalcpu") ?? 4
        self.performanceCoreCount = max(0, pCount)
        self.efficiencyCoreCount = max(0, eCount)
        self.previousTicks = Self.readRawTicks()
    }

    public mutating func collect() -> Sample {
        let currentTicks = Self.readRawTicks()
        defer { previousTicks = currentTicks }
        return Self.computeSample(
            previous: previousTicks,
            current: currentTicks,
            performanceCoreCount: performanceCoreCount,
            efficiencyCoreCount: efficiencyCoreCount
        )
    }

    /// Pure calculation helper exposed internally for deterministic unit tests.
    static func computeSample(
        previous: [CoreTicks],
        current: [CoreTicks],
        performanceCoreCount: Int,
        efficiencyCoreCount: Int
    ) -> Sample {
        guard !current.isEmpty, previous.count == current.count else {
            return Sample(
                total: 0.0,
                user: 0.0,
                system: 0.0,
                cores: Array(repeating: 0.0, count: current.count),
                performanceCoreCount: min(performanceCoreCount, current.count)
            )
        }

        var sumUser: UInt64 = 0
        var sumSystem: UInt64 = 0
        var sumTotal: UInt64 = 0
        var rawCoreUsage: [Double] = []
        rawCoreUsage.reserveCapacity(current.count)

        for idx in 0..<current.count {
            let prev = previous[idx]
            let curr = current[idx]
            let dUser = UInt64(curr.user &- prev.user)
            let dNice = UInt64(curr.nice &- prev.nice)
            let dSystem = UInt64(curr.system &- prev.system)
            let dIdle = UInt64(curr.idle &- prev.idle)
            let dUserCombined = dUser + dNice
            let dAll = dUserCombined + dSystem + dIdle

            sumUser += dUserCombined
            sumSystem += dSystem
            sumTotal += dAll

            if dAll > 0 {
                let busy = Double(dUserCombined + dSystem) / Double(dAll) * 100.0
                rawCoreUsage.append(min(max(busy, 0.0), 100.0))
            } else {
                rawCoreUsage.append(0.0)
            }
        }

        // On Apple Silicon (M1/M2), Darwin enumerates E-cores first (0..<eCount)
        // followed by P-cores (eCount..<eCount+pCount). Reorder to [P-cores..., E-cores...]
        // so ResourceMetrics.performanceCores matches the P-core slice.
        let orderedCores: [Double]
        if efficiencyCoreCount > 0,
           performanceCoreCount > 0,
           efficiencyCoreCount + performanceCoreCount == rawCoreUsage.count {
            let eSlice = rawCoreUsage.prefix(efficiencyCoreCount)
            let pSlice = rawCoreUsage.dropFirst(efficiencyCoreCount)
            orderedCores = Array(pSlice) + Array(eSlice)
        } else {
            orderedCores = rawCoreUsage
        }

        guard sumTotal > 0 else {
            return Sample(
                total: 0.0,
                user: 0.0,
                system: 0.0,
                cores: orderedCores,
                performanceCoreCount: min(performanceCoreCount, orderedCores.count)
            )
        }

        let userPct = min(max(Double(sumUser) / Double(sumTotal) * 100.0, 0.0), 100.0)
        let sysPct = min(max(Double(sumSystem) / Double(sumTotal) * 100.0, 0.0), 100.0)
        let totalPct = min(max(userPct + sysPct, 0.0), 100.0)

        return Sample(
            total: totalPct,
            user: userPct,
            system: sysPct,
            cores: orderedCores,
            performanceCoreCount: min(performanceCoreCount, orderedCores.count)
        )
    }

    private static func readRawTicks() -> [CoreTicks] {
        var cpuCount: natural_t = 0
        var cpuInfo: processor_info_array_t?
        var numCpuInfo: mach_msg_type_number_t = 0

        let result = host_processor_info(
            mach_host_self(),
            PROCESSOR_CPU_LOAD_INFO,
            &cpuCount,
            &cpuInfo,
            &numCpuInfo
        )
        guard result == KERN_SUCCESS, let info = cpuInfo else {
            return []
        }

        defer {
            let byteSize = vm_size_t(numCpuInfo) * vm_size_t(MemoryLayout<integer_t>.stride)
            vm_deallocate(mach_task_self_, vm_address_t(bitPattern: info), byteSize)
        }

        let stride = Int(CPU_STATE_MAX)
        var ticks: [CoreTicks] = []
        ticks.reserveCapacity(Int(cpuCount))
        for core in 0..<Int(cpuCount) {
            let base = core * stride
            ticks.append(
                CoreTicks(
                    user: UInt32(bitPattern: info[base + Int(CPU_STATE_USER)]),
                    system: UInt32(bitPattern: info[base + Int(CPU_STATE_SYSTEM)]),
                    idle: UInt32(bitPattern: info[base + Int(CPU_STATE_IDLE)]),
                    nice: UInt32(bitPattern: info[base + Int(CPU_STATE_NICE)])
                )
            )
        }
        return ticks
    }

    private static func sysctlInt(_ name: String) -> Int? {
        var value: Int32 = 0
        var size = MemoryLayout<Int32>.size
        guard sysctlbyname(name, &value, &size, nil, 0) == 0 else {
            return nil
        }
        return Int(value)
    }
}
