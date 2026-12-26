import Foundation
import NotchMonitorCore

/// Presentation store conforming to `MonitorRenderer` for the notch-side compact view (F-3.1, F-3.2, F-3.4, F-5.1).
@MainActor
public final class NotchCompactRenderer: ObservableObject, MonitorRenderer {
    @Published public private(set) var latestSnapshot: SystemSnapshot?
    @Published public var displayPhase: NotchDisplayPhase = .idle
    @Published public var settings: MonitorSettings = .default
    @Published public var isLaunchAtLoginEnabled: Bool = false
    @Published public var isLaunchAtLoginAvailable: Bool = false

    public var isPinned: Bool {
        displayPhase == .pinnedOpen
    }

    public var areWingsVisible: Bool {
        displayPhase != .idle
    }

    public init() {}

    public func render(latest: SystemSnapshot, history: [SystemSnapshot]) {
        latestSnapshot = latest
    }
}

/// Presentation store conforming to `MonitorRenderer` for the 3-tab pinned detail panel (F-3.3, F-3.4, F-3.5, F-5.1).
@MainActor
public final class PinnedPanelRenderer: ObservableObject, MonitorRenderer {
    @Published public private(set) var latestSnapshot: SystemSnapshot?
    @Published public private(set) var history: [SystemSnapshot] = []
    @Published public private(set) var latestAlert: AlertEvent?
    @Published public private(set) var statusNotice: StatusNotice?
    @Published public var activeTab: DetailPanelTab = .overview
    @Published public var settings: MonitorSettings = .default
    @Published public var effectivePollingInterval: PollingInterval = .standard
    @Published public var isLowPowerModeActive: Bool = false

    public init() {}

    public func render(latest: SystemSnapshot, history: [SystemSnapshot]) {
        latestSnapshot = latest
        self.history = history
    }

    public func recordAlert(_ event: AlertEvent) {
        latestAlert = event
    }

    public func clearAlert() {
        latestAlert = nil
    }

    public func showNotice(_ notice: StatusNotice?) {
        statusNotice = notice
    }

    public func clearNotice() {
        statusNotice = nil
    }
}

/// Formatting helpers that distinguish missing/invalid readings from measured zero.
public enum MetricFormatters {
    public static func wholePercent(_ value: Double?) -> String {
        guard let value, value.isFinite else {
            return "--%"
        }
        return String(format: "%.0f%%", max(0.0, value))
    }

    public static func oneDecimalPercent(_ value: Double?) -> String {
        guard let value, value.isFinite else {
            return "--%"
        }
        return String(format: "%.1f%%", max(0.0, value))
    }

    public static func celsius(_ value: Double?) -> String {
        guard let value, value.isFinite else {
            return "--°C"
        }
        return String(format: "%.0f°C", value)
    }

    public static func bytes(_ value: Double) -> String {
        guard value.isFinite, value >= 0 else {
            return "--"
        }
        let gigabyte = 1_073_741_824.0
        let megabyte = 1_048_576.0
        if value >= gigabyte {
            return String(format: "%.1f GB", value / gigabyte)
        }
        return String(format: "%.0f MB", value / megabyte)
    }

    public static func throughput(_ bytesPerSecond: Double) -> String {
        guard bytesPerSecond.isFinite, bytesPerSecond >= 0 else {
            return "--"
        }
        let megabyte = 1_048_576.0
        let kilobyte = 1_024.0
        if bytesPerSecond >= megabyte {
            return String(format: "%.1f MB/s", bytesPerSecond / megabyte)
        }
        if bytesPerSecond >= kilobyte {
            return String(format: "%.0f KB/s", bytesPerSecond / kilobyte)
        }
        return String(format: "%.0f B/s", bytesPerSecond)
    }

    /// Ultra-compact throughput text for notch-side wing slots (e.g. `1.2M`, `340K`).
    public static func compactThroughput(_ bytesPerSecond: Double?) -> String {
        guard let bytesPerSecond, bytesPerSecond.isFinite, bytesPerSecond >= 0 else {
            return "--"
        }
        let megabyte = 1_048_576.0
        let kilobyte = 1_024.0
        if bytesPerSecond >= megabyte {
            return String(format: "%.1fM", bytesPerSecond / megabyte)
        }
        if bytesPerSecond >= kilobyte {
            return String(format: "%.0fK", bytesPerSecond / kilobyte)
        }
        return String(format: "%.0fB", bytesPerSecond)
    }

    public static func vector3(_ value: Vector3?) -> String {
        guard let value,
              value.x.isFinite,
              value.y.isFinite,
              value.z.isFinite else {
            return "N/A"
        }
        return String(format: "(%.2f, %.2f, %.2f)", value.x, value.y, value.z)
    }

    public static func lux(_ value: Double?) -> String {
        guard let value, value.isFinite else {
            return "N/A"
        }
        return String(format: "%.0f lux", value)
    }

    public static func degrees(_ value: Double?) -> String {
        guard let value, value.isFinite else {
            return "N/A"
        }
        return String(format: "%.0f°", value)
    }

    /// Formats storage capacity in decimal GB (matching macOS Storage settings).
    public static func storageSummary(usedBytes: Double?, totalBytes: Double?) -> String? {
        guard let usedBytes, let totalBytes,
              usedBytes.isFinite, totalBytes.isFinite,
              usedBytes >= 0, totalBytes > 0 else {
            return nil
        }
        let decimalGB = 1_000_000_000.0
        let usedGB = usedBytes / decimalGB
        let totalGB = totalBytes / decimalGB
        return String(format: "%.0f/%.0f GB", usedGB, totalGB)
    }

    public static func uptime(_ seconds: TimeInterval?) -> String {
        guard let seconds, seconds.isFinite, seconds >= 0 else {
            return "--"
        }
        let totalMinutes = Int(seconds) / 60
        let days = totalMinutes / (60 * 24)
        let hours = (totalMinutes % (60 * 24)) / 60
        let minutes = totalMinutes % 60
        if days > 0 {
            return "\(days)d \(hours)h"
        }
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        }
        return "\(minutes)m"
    }
}
