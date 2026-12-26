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

/// Configurable thresholds, sustained durations, minimum consecutive samples, and cooldown interval for `AlertEvaluator`.
/// Uses elapsed time + minimum sample count so 3s / 5s / 10s polling intervals behave consistently (F-1.5, F-7.1).
public struct AlertConfiguration: Sendable, Equatable {
    public let cpuThresholdPercent: Double
    public let cpuSustainedDuration: TimeInterval
    public let cpuMinimumSamples: Int
    public let temperatureThresholdCelsius: Double
    public let temperatureSustainedDuration: TimeInterval
    public let temperatureMinimumSamples: Int
    public let memoryThresholdRatio: Double
    public let batteryThresholdPercent: Double
    public let cooldownInterval: TimeInterval

    public static let `default` = AlertConfiguration()

    public init(
        cpuThresholdPercent: Double = 90.0,
        cpuSustainedDuration: TimeInterval = 10.0,
        cpuMinimumSamples: Int = 2,
        temperatureThresholdCelsius: Double = 95.0,
        temperatureSustainedDuration: TimeInterval = 10.0,
        temperatureMinimumSamples: Int = 2,
        memoryThresholdRatio: Double = 0.90,
        batteryThresholdPercent: Double = 20.0,
        cooldownInterval: TimeInterval = 300.0
    ) {
        self.cpuThresholdPercent = cpuThresholdPercent
        self.cpuSustainedDuration = max(0.0, cpuSustainedDuration)
        self.cpuMinimumSamples = max(1, cpuMinimumSamples)
        self.temperatureThresholdCelsius = temperatureThresholdCelsius
        self.temperatureSustainedDuration = max(0.0, temperatureSustainedDuration)
        self.temperatureMinimumSamples = max(1, temperatureMinimumSamples)
        self.memoryThresholdRatio = memoryThresholdRatio
        self.batteryThresholdPercent = batteryThresholdPercent
        self.cooldownInterval = max(0.0, cooldownInterval)
    }
}

/// Evaluates incoming `SystemSnapshot` values against threshold, sustained-duration,
/// and per-kind cooldown rules (F-1.5, F-7.1). Pure logic with zero OS notification side effects.
public struct AlertEvaluator: Sendable {
    public let configuration: AlertConfiguration

    private var breachStartedAt: [AlertKind: Date] = [:]
    private var consecutiveBreaches: [AlertKind: Int] = [:]
    private var lastFiredAt: [AlertKind: Date] = [:]

    public init(configuration: AlertConfiguration = .default) {
        self.configuration = configuration
    }

    /// Evaluates one snapshot at arbitrary polling cadence (3s / 5s / 10s / etc.)
    /// and returns any alert events that should fire.
    public mutating func evaluate(_ snapshot: SystemSnapshot) -> [AlertEvent] {
        var events: [AlertEvent] = []
        let resources = snapshot.resources

        let cpuBreached = resources.cpuTotal.isFinite
            && resources.cpuTotal >= configuration.cpuThresholdPercent
        if let event = evaluateRule(
            kind: .highCPU,
            isBreaching: cpuBreached,
            requiredDuration: configuration.cpuSustainedDuration,
            minimumSamples: configuration.cpuMinimumSamples,
            timestamp: snapshot.timestamp,
            title: "High CPU Usage",
            message: String(
                format: "CPU usage stayed at or above %.0f%% for %.0f seconds (now %.0f%%).",
                configuration.cpuThresholdPercent,
                configuration.cpuSustainedDuration,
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
            requiredDuration: configuration.temperatureSustainedDuration,
            minimumSamples: configuration.temperatureMinimumSamples,
            timestamp: snapshot.timestamp,
            title: "High Temperature",
            message: String(
                format: "Max temperature stayed at or above %.0f°C for %.0f seconds (now %.0f°C).",
                configuration.temperatureThresholdCelsius,
                configuration.temperatureSustainedDuration,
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
            requiredDuration: 0.0,
            minimumSamples: 1,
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
            requiredDuration: 0.0,
            minimumSamples: 1,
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
        breachStartedAt.removeAll()
        consecutiveBreaches.removeAll()
        lastFiredAt.removeAll()
    }

    private mutating func evaluateRule(
        kind: AlertKind,
        isBreaching: Bool,
        requiredDuration: TimeInterval,
        minimumSamples: Int,
        timestamp: Date,
        title: String,
        message: String
    ) -> AlertEvent? {
        guard isBreaching else {
            breachStartedAt[kind] = nil
            consecutiveBreaches[kind] = 0
            return nil
        }

        let startedAt: Date
        if let existing = breachStartedAt[kind], timestamp >= existing {
            startedAt = existing
        } else {
            startedAt = timestamp
            breachStartedAt[kind] = timestamp
        }

        let streak = (consecutiveBreaches[kind] ?? 0) + 1
        consecutiveBreaches[kind] = streak

        let elapsed = timestamp.timeIntervalSince(startedAt)
        guard streak >= minimumSamples,
              elapsed >= requiredDuration,
              canFire(kind, at: timestamp) else {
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
