import Foundation

/// User-selectable polling cadence in seconds (F-7.1).
public enum PollingInterval: Int, Codable, Sendable, Equatable, Hashable, CaseIterable {
    case fast = 3
    case standard = 5
    case eco = 10

    public var seconds: TimeInterval {
        TimeInterval(rawValue)
    }

    public var displayName: String {
        switch self {
        case .fast:
            return "3秒 (高速)"
        case .standard:
            return "5秒 (標準)"
        case .eco:
            return "10秒 (省電力)"
        }
    }

    public var shortLabel: String {
        "\(rawValue)秒"
    }

    /// Describes the time span represented by 60 ring-buffer samples at this interval.
    public func historyWindowLabel(capacity: Int = SnapshotBuffer.defaultCapacity) -> String {
        let totalSeconds = rawValue * max(1, capacity)
        if totalSeconds >= 60 && totalSeconds % 60 == 0 {
            return "直近 \(totalSeconds / 60) 分 / \(rawValue)秒間隔"
        }
        return "直近 \(totalSeconds) 秒 / \(rawValue)秒間隔"
    }
}

/// Idle appearance of the notch-flanking area when not hovered or pinned (F-3.2).
public enum IdleAppearance: String, Codable, Sendable, Equatable, Hashable, CaseIterable {
    case hidden
    case minimalBar
    case minimalIcon
    case minimalHybrid

    public var displayName: String {
        switch self {
        case .hidden:
            return "完全非表示"
        case .minimalBar:
            return "極細横バー"
        case .minimalIcon:
            return "脈動ミニアイコン"
        case .minimalHybrid:
            return "アイコン＋横バー"
        }
    }
}

/// Animation style used when expanding and collapsing notch wings on hover (F-3.2).
public enum ExpandAnimationStyle: String, Codable, Sendable, Equatable, Hashable, CaseIterable {
    case slideAndFade
    case fadeOnly

    public var displayName: String {
        switch self {
        case .slideAndFade:
            return "スライド＋フェード"
        case .fadeOnly:
            return "フェードのみ"
        }
    }
}

/// Three-stage display phase for the notch UI (F-3.2).
public enum NotchDisplayPhase: String, Sendable, Equatable, Hashable {
    case idle
    case hoverExpanded
    case pinnedOpen
}

/// Three tabs displayed inside the detail panel (F-3.3).
public enum DetailPanelTab: String, Codable, Sendable, Equatable, Hashable, CaseIterable {
    case overview
    case detailsAndSensors
    case settings

    public var displayName: String {
        switch self {
        case .overview:
            return "概要"
        case .detailsAndSensors:
            return "詳細・センサー"
        case .settings:
            return "設定"
        }
    }
}

/// Metrics assignable to the four notch compact wing slots (F-3.4).
public enum CompactMetricKind: String, Codable, Sendable, Equatable, Hashable, CaseIterable {
    case cpuPercent
    case temperature
    case memoryPercent
    case batteryPercent
    case gpuPercent
    case netThroughput
    case diskThroughput

    public var displayName: String {
        switch self {
        case .cpuPercent:
            return "CPU %"
        case .temperature:
            return "温度"
        case .memoryPercent:
            return "MEM %"
        case .batteryPercent:
            return "バッテリー %"
        case .gpuPercent:
            return "GPU %"
        case .netThroughput:
            return "Net 速度"
        case .diskThroughput:
            return "Disk 速度"
        }
    }
}

/// Optional monitoring blocks that can be toggled on/off in UI and collection (F-3.4, F-7.2).
/// Alert-critical core metrics (CPU, Memory, Temperature, Battery, Self) stay always enabled.
public enum OptionalMonitorModule: String, Codable, Sendable, Equatable, Hashable, CaseIterable {
    case gpu
    case disk
    case network
    case history
    case processes
    case sensors

    public var displayName: String {
        switch self {
        case .gpu:
            return "GPU"
        case .disk:
            return "Disk"
        case .network:
            return "Net"
        case .history:
            return "グラフ"
        case .processes:
            return "プロセス"
        case .sensors:
            return "センサー"
        }
    }
}

/// Read-only probe result recording which hardware sensors are measurable on this Mac (F-2.5).
public struct SensorAvailability: Codable, Sendable, Equatable {
    public var ambientLight: Bool
    public var screenBrightness: Bool
    public var hingeAngle: Bool
    public var accelerometer: Bool
    public var gyroscope: Bool

    public static let allAvailable = SensorAvailability(
        ambientLight: true,
        screenBrightness: true,
        hingeAngle: true,
        accelerometer: true,
        gyroscope: true
    )

    public static let noneAvailable = SensorAvailability(
        ambientLight: false,
        screenBrightness: false,
        hingeAngle: false,
        accelerometer: false,
        gyroscope: false
    )

    public init(
        ambientLight: Bool,
        screenBrightness: Bool,
        hingeAngle: Bool,
        accelerometer: Bool,
        gyroscope: Bool
    ) {
        self.ambientLight = ambientLight
        self.screenBrightness = screenBrightness
        self.hingeAngle = hingeAngle
        self.accelerometer = accelerometer
        self.gyroscope = gyroscope
    }

    public var hasAnyAvailable: Bool {
        ambientLight || screenBrightness || hingeAngle || accelerometer || gyroscope
    }

    public var availableCount: Int {
        [ambientLight, screenBrightness, hingeAngle, accelerometer, gyroscope]
            .filter { $0 }
            .count
    }
}

/// Persisted local application settings stored in `settings.json` (F-8.2).
public struct MonitorSettings: Codable, Sendable, Equatable {
    public static let currentSchemaVersion = 1

    public var schemaVersion: Int
    public var pollingInterval: PollingInterval
    public var idleAppearance: IdleAppearance
    public var expandAnimation: ExpandAnimationStyle
    public var compactLeftMetrics: [CompactMetricKind]
    public var compactRightMetrics: [CompactMetricKind]
    public var enabledModules: Set<OptionalMonitorModule>
    public var sensorAvailability: SensorAvailability?

    public static let `default` = MonitorSettings()

    public init(
        schemaVersion: Int = MonitorSettings.currentSchemaVersion,
        pollingInterval: PollingInterval = .standard,
        idleAppearance: IdleAppearance = .hidden,
        expandAnimation: ExpandAnimationStyle = .slideAndFade,
        compactLeftMetrics: [CompactMetricKind] = [.cpuPercent, .temperature],
        compactRightMetrics: [CompactMetricKind] = [.memoryPercent, .batteryPercent],
        enabledModules: Set<OptionalMonitorModule> = Set(OptionalMonitorModule.allCases),
        sensorAvailability: SensorAvailability? = nil
    ) {
        self.schemaVersion = schemaVersion
        self.pollingInterval = pollingInterval
        self.idleAppearance = idleAppearance
        self.expandAnimation = expandAnimation
        self.compactLeftMetrics = Self.normalizedWingMetrics(compactLeftMetrics, fallback: [.cpuPercent, .temperature])
        self.compactRightMetrics = Self.normalizedWingMetrics(compactRightMetrics, fallback: [.memoryPercent, .batteryPercent])
        self.enabledModules = enabledModules
        self.sensorAvailability = sensorAvailability
    }

    private enum CodingKeys: String, CodingKey {
        case schemaVersion
        case pollingInterval
        case idleAppearance
        case expandAnimation
        case compactLeftMetrics
        case compactRightMetrics
        case enabledModules
        case sensorAvailability
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let version = try container.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? Self.currentSchemaVersion
        let polling = try container.decodeIfPresent(PollingInterval.self, forKey: .pollingInterval) ?? .standard
        let idle = try container.decodeIfPresent(IdleAppearance.self, forKey: .idleAppearance) ?? .hidden
        let animation = try container.decodeIfPresent(ExpandAnimationStyle.self, forKey: .expandAnimation) ?? .slideAndFade
        let left = try container.decodeIfPresent([CompactMetricKind].self, forKey: .compactLeftMetrics) ?? [.cpuPercent, .temperature]
        let right = try container.decodeIfPresent([CompactMetricKind].self, forKey: .compactRightMetrics) ?? [.memoryPercent, .batteryPercent]
        let modules = try container.decodeIfPresent(Set<OptionalMonitorModule>.self, forKey: .enabledModules) ?? Set(OptionalMonitorModule.allCases)
        let availability = try container.decodeIfPresent(SensorAvailability.self, forKey: .sensorAvailability)

        self.init(
            schemaVersion: version,
            pollingInterval: polling,
            idleAppearance: idle,
            expandAnimation: animation,
            compactLeftMetrics: left,
            compactRightMetrics: right,
            enabledModules: modules,
            sensorAvailability: availability
        )
    }

    public func isModuleEnabled(_ module: OptionalMonitorModule) -> Bool {
        enabledModules.contains(module)
    }

    public func usesCompactMetric(_ metric: CompactMetricKind) -> Bool {
        compactLeftMetrics.contains(metric) || compactRightMetrics.contains(metric)
    }

    private static func normalizedWingMetrics(
        _ metrics: [CompactMetricKind],
        fallback: [CompactMetricKind]
    ) -> [CompactMetricKind] {
        var result = Array(metrics.prefix(2))
        while result.count < 2 {
            result.append(fallback[result.count])
        }
        return result
    }
}

/// Resolved runtime sampling profile derived from settings, Low Power Mode, and panel/tab state (F-7.1〜F-7.4).
public struct CollectionProfile: Sendable, Equatable {
    public let effectiveInterval: PollingInterval
    public let collectGPU: Bool
    public let collectDisk: Bool
    public let collectNetwork: Bool
    public let collectProcesses: Bool
    public let collectSensors: Bool
    public let sensorAvailability: SensorAvailability?

    public static let full = CollectionProfile(
        effectiveInterval: .standard,
        collectGPU: true,
        collectDisk: true,
        collectNetwork: true,
        collectProcesses: true,
        collectSensors: true,
        sensorAvailability: nil
    )

    public init(
        effectiveInterval: PollingInterval,
        collectGPU: Bool,
        collectDisk: Bool,
        collectNetwork: Bool,
        collectProcesses: Bool,
        collectSensors: Bool,
        sensorAvailability: SensorAvailability?
    ) {
        self.effectiveInterval = effectiveInterval
        self.collectGPU = collectGPU
        self.collectDisk = collectDisk
        self.collectNetwork = collectNetwork
        self.collectProcesses = collectProcesses
        self.collectSensors = collectSensors
        self.sensorAvailability = sensorAvailability
    }

    public var intervalSeconds: TimeInterval {
        effectiveInterval.seconds
    }

    /// Computes the active polling interval and collectors based on settings, Low Power Mode, and UI state.
    public static func resolve(
        settings: MonitorSettings,
        isLowPowerMode: Bool,
        isPanelVisible: Bool,
        activeTab: DetailPanelTab
    ) -> CollectionProfile {
        let interval: PollingInterval = isLowPowerMode ? .eco : settings.pollingInterval
        let isOverviewOpen = isPanelVisible && activeTab == .overview
        let isDetailsOpen = isPanelVisible && activeTab == .detailsAndSensors

        let collectGPU = settings.isModuleEnabled(.gpu)
            && (isOverviewOpen || settings.usesCompactMetric(.gpuPercent))
        let collectDisk = settings.isModuleEnabled(.disk)
            && (isOverviewOpen || settings.usesCompactMetric(.diskThroughput))
        let collectNetwork = settings.isModuleEnabled(.network)
            && (isOverviewOpen || settings.usesCompactMetric(.netThroughput))
        let collectProcesses = settings.isModuleEnabled(.processes) && isDetailsOpen
        let hasMeasurableSensor = settings.sensorAvailability?.hasAnyAvailable ?? true
        let collectSensors = settings.isModuleEnabled(.sensors) && isDetailsOpen && hasMeasurableSensor

        return CollectionProfile(
            effectiveInterval: interval,
            collectGPU: collectGPU,
            collectDisk: collectDisk,
            collectNetwork: collectNetwork,
            collectProcesses: collectProcesses,
            collectSensors: collectSensors,
            sensorAvailability: settings.sensorAvailability
        )
    }
}
