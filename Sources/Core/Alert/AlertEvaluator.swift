import Foundation

/// Threshold alert categories defined in F-1.5.
public enum AlertKind: String, Sendable, Equatable, Hashable, CaseIterable {
    case highCPU
    case highTemperature
    case highMemory
    case lowBattery
}

/// An alert emitted when a metric breaches its threshold and passes cooldown checks (F-1.5).
public struct AlertEvent: Sendable, Equatable {
    public let kind: AlertKind
    public let timestamp: Date
    public let title: String
    public let message: String

    public init(
        kind: AlertKind,
        timestamp: Date,
        title: String,
        message: String
    ) {
        self.kind = kind
        self.timestamp = timestamp
        self.title = title
        self.message = message
    }
}

/// Configurable thresholds, sustained durations, and cooldown interval for `AlertEvaluator`.
public struct AlertConfiguration: Sendable, Equatable {
    public let cpuThresholdPercent: Double
    public let cpuSustainedSamples: Int
    public let temperatureThresholdCelsius: Double
    public let temperatureSustainedSamples: Int
    public let memoryThresholdRatio: Double
    public let batteryThresholdPercent: Double
    public let cooldownInterval: TimeInterval

    public static let `default` = AlertConfiguration()

    public init(
        cpuThresholdPercent: Double = 90.0,
        cpuSustainedSamples: Int = 10,
        temperatureThresholdCelsius: Double = 95.0,
        temperatureSustainedSamples: Int = 10,
        memoryThresholdRatio: Double = 0.90,
        batteryThresholdPercent: Double = 20.0,
        cooldownInterval: TimeInterval = 300.0
    ) {
        self.cpuThresholdPercent = cpuThresholdPercent
        self.cpuSustainedSamples = max(1, cpuSustainedSamples)
        self.temperatureThresholdCelsius = temperatureThresholdCelsius
        self.temperatureSustainedSamples = max(1, temperatureSustainedSamples)
        self.memoryThresholdRatio = memoryThresholdRatio
        self.batteryThresholdPercent = batteryThresholdPercent
        self.cooldownInterval = max(0.0, cooldownInterval)
    }
}

/// Evaluates incoming `SystemSnapshot` values against threshold, sustained-duration,
/// and per-kind cooldown rules (F-1.5). Pure logic with zero OS notification side effects.
public struct AlertEvaluator: Sendable {
    public let configuration: AlertConfiguration

    private var consecutiveBreaches: [AlertKind: Int] = [:]
    private var lastFiredAt: [AlertKind: Date] = [:]

    public init(configuration: AlertConfiguration = .default) {
        self.configuration = configuration
    }

    /// Evaluates one 1-second snapshot and returns any alert events that should fire.
    public mutating func evaluate(_ snapshot: SystemSnapshot) -> [AlertEvent] {
        var events: [AlertEvent] = []
        let resources = snapshot.resources

        let cpuBreached = resources.cpuTotal.isFinite
            && resources.cpuTotal >= configuration.cpuThresholdPercent
        if let event = evaluateRule(
            kind: .highCPU,
            isBreaching: cpuBreached,
            requiredStreak: configuration.cpuSustainedSamples,
            timestamp: snapshot.timestamp,
            title: "High CPU Usage",
            message: String(
                format: "CPU usage stayed at or above %.0f%% for %d seconds (now %.0f%%).",
                configuration.cpuThresholdPercent,
                configuration.cpuSustainedSamples,
                resources.cpuTotal
            )
        ) {
            events.append(event)
        }

        let tempValue = resources.temperatureMax
        let tempBreached = tempValue.map {
            $0.isFinite && $0 >= configuration.temperatureThresholdCelsius
        } ?? false
        if let event = evaluateRule(
            kind: .highTemperature,
            isBreaching: tempBreached,
            requiredStreak: configuration.temperatureSustainedSamples,
            timestamp: snapshot.timestamp,
            title: "High Temperature",
            message: String(
                format: "Max temperature stayed at or above %.0f°C for %d seconds (now %.0f°C).",
                configuration.temperatureThresholdCelsius,
                configuration.temperatureSustainedSamples,
                tempValue ?? 0.0
            )
        ) {
            events.append(event)
        }

        let memoryRatioBreached = resources.memoryUsedRatio.isFinite
            && resources.memoryUsedRatio >= configuration.memoryThresholdRatio
        let memoryPressureCritical = resources.memoryPressure == .critical
        let memoryBreached = memoryRatioBreached || memoryPressureCritical
        if let event = evaluateRule(
            kind: .highMemory,
            isBreaching: memoryBreached,
            requiredStreak: 1,
            timestamp: snapshot.timestamp,
            title: "High Memory Usage",
            message: memoryPressureCritical
                ? String(
                    format: "Memory pressure is Critical (usage %.0f%%).",
                    resources.memoryUsedPercent.isFinite ? resources.memoryUsedPercent : 0.0
                )
                : String(
                    format: "Memory usage reached %.0f%% (threshold %.0f%%).",
                    resources.memoryUsedPercent,
                    configuration.memoryThresholdRatio * 100.0
                )
        ) {
            events.append(event)
        }

        let batteryValue = resources.batteryPercent
        let batteryBreached = !resources.isCharging
            && (batteryValue.map {
                $0.isFinite && $0 >= 0.0 && $0 <= configuration.batteryThresholdPercent
            } ?? false)
        if let event = evaluateRule(
            kind: .lowBattery,
            isBreaching: batteryBreached,
            requiredStreak: 1,
            timestamp: snapshot.timestamp,
            title: "Low Battery",
            message: String(
                format: "Battery dropped to %.0f%% while discharging.",
                batteryValue ?? 0.0
            )
        ) {
            events.append(event)
        }

        return events
    }

    /// Resets all sustained-breach streaks and cooldown timestamps.
    public mutating func reset() {
        consecutiveBreaches.removeAll()
        lastFiredAt.removeAll()
    }

    private mutating func evaluateRule(
        kind: AlertKind,
        isBreaching: Bool,
        requiredStreak: Int,
        timestamp: Date,
        title: String,
        message: String
    ) -> AlertEvent? {
        guard isBreaching else {
            consecutiveBreaches[kind] = 0
            return nil
        }

        let streak = (consecutiveBreaches[kind] ?? 0) + 1
        consecutiveBreaches[kind] = streak

        guard streak >= requiredStreak, canFire(kind, at: timestamp) else {
            return nil
        }

        lastFiredAt[kind] = timestamp
        return AlertEvent(
            kind: kind,
            timestamp: timestamp,
            title: title,
            message: message
        )
    }

    private func canFire(_ kind: AlertKind, at timestamp: Date) -> Bool {
        guard let previous = lastFiredAt[kind] else {
            return true
        }
        return timestamp.timeIntervalSince(previous) >= configuration.cooldownInterval
    }
}
