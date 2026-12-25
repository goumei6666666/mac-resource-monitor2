import Darwin
import Foundation

/// Read-only network throughput collector via POSIX `getifaddrs` (F-1.1, F-6.1, F-8.1).
/// Inspects local interface byte counters only; performs zero network transmission.
public struct NetworkMetricsCollector: Sendable {
    public struct Sample: Sendable, Equatable {
        public let inBps: Double
        public let outBps: Double
        public let primaryInterface: String?
    }

    private var previousCounters: [String: (inBytes: UInt32, outBytes: UInt32)]
    private var previousTimestamp: Date

    public init(now: Date = Date()) {
        self.previousCounters = Self.readInterfaceCounters()
        self.previousTimestamp = now
    }

    public mutating func collect(at now: Date) -> Sample {
        let current = Self.readInterfaceCounters()
        let elapsed = now.timeIntervalSince(previousTimestamp)

        defer {
            previousCounters = current
            previousTimestamp = now
        }

        let primaryInterface = Self.selectPrimaryInterface(from: current)

        guard elapsed > 0.05 else {
            return Sample(inBps: 0.0, outBps: 0.0, primaryInterface: primaryInterface)
        }

        var deltaIn: UInt64 = 0
        var deltaOut: UInt64 = 0

        for (name, curr) in current {
            guard let prev = previousCounters[name] else {
                continue
            }
            // UInt32 wrapping subtraction handles 4 GiB counter wrap cleanly.
            deltaIn += UInt64(curr.inBytes &- prev.inBytes)
            deltaOut += UInt64(curr.outBytes &- prev.outBytes)
        }

        return Sample(
            inBps: Double(deltaIn) / elapsed,
            outBps: Double(deltaOut) / elapsed,
            primaryInterface: primaryInterface
        )
    }

    private static func selectPrimaryInterface(
        from counters: [String: (inBytes: UInt32, outBytes: UInt32)]
    ) -> String? {
        if counters["en0"] != nil {
            return "en0"
        }
        if let firstEn = counters.keys.filter({ $0.hasPrefix("en") }).sorted().first {
            return firstEn
        }
        return counters.keys.sorted().first
    }

    private static func readInterfaceCounters() -> [String: (inBytes: UInt32, outBytes: UInt32)] {
        var addrsPointer: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&addrsPointer) == 0, let firstAddr = addrsPointer else {
            return [:]
        }
        defer { freeifaddrs(firstAddr) }

        var counters: [String: (inBytes: UInt32, outBytes: UInt32)] = [:]
        var cursor: UnsafeMutablePointer<ifaddrs>? = firstAddr

        while let current = cursor {
            let interface = current.pointee
            cursor = interface.ifa_next

            let flags = Int32(interface.ifa_flags)
            let isUp = (flags & IFF_UP) != 0
            let isRunning = (flags & IFF_RUNNING) != 0
            let isLoopback = (flags & IFF_LOOPBACK) != 0
            guard isUp, isRunning, !isLoopback,
                  let addr = interface.ifa_addr,
                  addr.pointee.sa_family == UInt8(AF_LINK),
                  let dataPtr = interface.ifa_data else {
                continue
            }

            let name = String(cString: interface.ifa_name)
            let data = dataPtr.assumingMemoryBound(to: if_data.self).pointee
            counters[name] = (data.ifi_ibytes, data.ifi_obytes)
        }

        return counters
    }
}
