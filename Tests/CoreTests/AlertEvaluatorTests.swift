import Foundation
import Testing
@testable import NotchMonitorCore

@Suite("AlertEvaluator Tests")
struct AlertEvaluatorTests {
    private static let baseDate = Date(timeIntervalSince1970: 1_700_000_000)

    private func makeSnapshot(
        secondOffset: TimeInterval,
        cpuTotal: Double = 25.0,
        temperatureMax: Double? = 55.0,
        memoryUsedRatio: Double = 0.55,
        memoryPressure: MemoryPressure = .normal,
        batteryPercent: Double? = 80.0,
        isCharging: Bool = false
    ) -> SystemSnapshot {
        SystemSnapshot(
            timestamp: Self.baseDate.addingTimeInterval(secondOffset),
            resources: ResourceMetrics(
                cpuTotal: cpuTotal,
                cpuUser: cpuTotal * 0.75,
                cpuSystem: cpuTotal * 0.25,
                cpuCores: Array(repeating: cpuTotal, count: 8),
                gpuUsage: 10.0,
                memoryUsedRatio: memoryUsedRatio,
                memoryPressure: memoryPressure,
                swapUsedBytes: 0.0,
                diskReadBps: 0.0,
                diskWriteBps: 0.0,
                netInBps: 0.0,
                netOutBps: 0.0,
                temperatureMax: temperatureMax,
                batteryPercent: batteryPercent,
                isCharging: isCharging
            ),
            topCpuProcesses: [],
            topMemProcesses: [],
            sensors: SensorMetrics(
                accelerometer: nil,
                gyroscope: nil,
                ambientLightLux: nil,
                hingeAngleDeg: nil
            ),
            selfLoad: SelfMetrics(cpuPercent: 0.3, memoryBytes: 25_000_000)
        )
    }

    @Test("High CPU does not fire at 9 consecutive seconds and fires on the 10th")
    func testHighCPUDoesNotFireAtNineConsecutiveSecondsAndFiresAtTen() {
        var evaluator = AlertEvaluator()

        for second in 0..<9 {
            let events = evaluator.evaluate(makeSnapshot(secondOffset: TimeInterval(second), cpuTotal: 90.0))
            #expect(events.isEmpty)
        }

        let tenthEvents = evaluator.evaluate(makeSnapshot(secondOffset: 9, cpuTotal: 90.0))
        #expect(tenthEvents.count == 1)
        #expect(tenthEvents.first?.kind == .highCPU)
    }

    @Test("High CPU streak resets when reading drops below threshold")
    func testHighCPUStreakResetsWhenReadingDropsBelowThreshold() {
        var evaluator = AlertEvaluator()

        for second in 0..<9 {
            #expect(evaluator.evaluate(makeSnapshot(secondOffset: TimeInterval(second), cpuTotal: 95.0)).isEmpty)
        }
        // Single normal sample breaks the streak.
        #expect(evaluator.evaluate(makeSnapshot(secondOffset: 9, cpuTotal: 89.9)).isEmpty)

        // Needs a fresh 10 consecutive seconds after recovery.
        for second in 10..<19 {
            #expect(evaluator.evaluate(makeSnapshot(secondOffset: TimeInterval(second), cpuTotal: 95.0)).isEmpty)
        }
        let events = evaluator.evaluate(makeSnapshot(secondOffset: 19, cpuTotal: 95.0))
        #expect(events.map(\.kind) == [.highCPU])
    }

    @Test("High CPU suppresses duplicate alerts within 300s cooldown and allows re-fire at 300s")
    func testHighCPURespectsThreeHundredSecondCooldown() {
        var evaluator = AlertEvaluator()

        // Fire at t = 9s.
        for second in 0..<9 {
            #expect(evaluator.evaluate(makeSnapshot(secondOffset: TimeInterval(second), cpuTotal: 92.0)).isEmpty)
        }
        let initialFire = evaluator.evaluate(makeSnapshot(secondOffset: 9, cpuTotal: 92.0))
        #expect(initialFire.map(\.kind) == [.highCPU])

        // Continuous high CPU during cooldown (t = 10...308 -> 299s after fire) must not re-fire.
        for second in 10...308 {
            let events = evaluator.evaluate(makeSnapshot(secondOffset: TimeInterval(second), cpuTotal: 92.0))
            #expect(events.isEmpty)
        }

        // At t = 309s (exactly 300s since last fire), alert is allowed to fire again.
        let refire = evaluator.evaluate(makeSnapshot(secondOffset: 309, cpuTotal: 92.0))
        #expect(refire.map(\.kind) == [.highCPU])
    }

    @Test("High temperature does not fire at 9 seconds and fires at 10 consecutive seconds")
    func testHighTemperatureDoesNotFireAtNineSecondsAndFiresAtTen() {
        var evaluator = AlertEvaluator()

        for second in 0..<9 {
            let events = evaluator.evaluate(makeSnapshot(secondOffset: TimeInterval(second), temperatureMax: 95.0))
            #expect(events.isEmpty)
        }

        let tenthEvents = evaluator.evaluate(makeSnapshot(secondOffset: 9, temperatureMax: 96.5))
        #expect(tenthEvents.map(\.kind) == [.highTemperature])
    }

    @Test("Missing and invalid temperature readings do not fire and reset streak")
    func testMissingAndInvalidTemperatureReadingsDoNotFireAndResetStreak() {
        var evaluator = AlertEvaluator()

        for second in 0..<9 {
            #expect(evaluator.evaluate(makeSnapshot(secondOffset: TimeInterval(second), temperatureMax: 98.0)).isEmpty)
        }
        // Missing temperature resets streak.
        #expect(evaluator.evaluate(makeSnapshot(secondOffset: 9, temperatureMax: nil)).isEmpty)
        // NaN temperature does not fire and keeps streak at 0.
        #expect(evaluator.evaluate(makeSnapshot(secondOffset: 10, temperatureMax: .nan)).isEmpty)
        // Measured zero is not high temperature.
        #expect(evaluator.evaluate(makeSnapshot(secondOffset: 11, temperatureMax: 0.0)).isEmpty)
    }

    @Test("High memory fires immediately at 90% ratio or Critical pressure with 300s cooldown")
    func testHighMemoryFiresAtNinetyPercentOrCriticalPressure() {
        var evaluator = AlertEvaluator()

        let ratioEvents = evaluator.evaluate(makeSnapshot(secondOffset: 0, memoryUsedRatio: 0.90, memoryPressure: .warning))
        #expect(ratioEvents.map(\.kind) == [.highMemory])

        // Suppressed within cooldown even under Critical pressure.
        let suppressed = evaluator.evaluate(makeSnapshot(secondOffset: 299, memoryUsedRatio: 0.70, memoryPressure: .critical))
        #expect(suppressed.isEmpty)

        // Fires again at 300s via Critical pressure even when ratio is below 90%.
        let criticalEvents = evaluator.evaluate(makeSnapshot(secondOffset: 300, memoryUsedRatio: 0.70, memoryPressure: .critical))
        #expect(criticalEvents.map(\.kind) == [.highMemory])
    }

    @Test("Low battery fires at 20% or measured zero only when discharging, ignoring missing or invalid values")
    func testLowBatteryFiresOnlyWhenDischargingAndIgnoresInvalidValues() {
        var evaluator = AlertEvaluator()

        // Charging at 10% should NOT fire.
        #expect(evaluator.evaluate(makeSnapshot(secondOffset: 0, batteryPercent: 10.0, isCharging: true)).isEmpty)
        // Missing battery reading should NOT fire.
        #expect(evaluator.evaluate(makeSnapshot(secondOffset: 1, batteryPercent: nil, isCharging: false)).isEmpty)
        // Invalid negative or NaN battery reading should NOT fire.
        #expect(evaluator.evaluate(makeSnapshot(secondOffset: 2, batteryPercent: -5.0, isCharging: false)).isEmpty)
        #expect(evaluator.evaluate(makeSnapshot(secondOffset: 3, batteryPercent: .nan, isCharging: false)).isEmpty)

        // Discharging at 20% fires immediately.
        let lowEvents = evaluator.evaluate(makeSnapshot(secondOffset: 4, batteryPercent: 20.0, isCharging: false))
        #expect(lowEvents.map(\.kind) == [.lowBattery])

        // Discharging at measured 0% after 300s cooldown fires.
        let zeroEvents = evaluator.evaluate(makeSnapshot(secondOffset: 304, batteryPercent: 0.0, isCharging: false))
        #expect(zeroEvents.map(\.kind) == [.lowBattery])
    }

    @Test("Cooldown is tracked independently per alert kind")
    func testCooldownIsTrackedIndependentlyPerAlertKind() {
        var evaluator = AlertEvaluator()

        let memEvent = evaluator.evaluate(makeSnapshot(secondOffset: 0, memoryUsedRatio: 0.95))
        #expect(memEvent.map(\.kind) == [.highMemory])

        // Low battery should still fire even though highMemory is in cooldown.
        let battEvent = evaluator.evaluate(makeSnapshot(secondOffset: 1, memoryUsedRatio: 0.95, batteryPercent: 15.0, isCharging: false))
        #expect(battEvent.map(\.kind) == [.lowBattery])
    }

    @Test("Reset clears both sustained streaks and cooldowns")
    func testResetClearsStreaksAndCooldowns() {
        var evaluator = AlertEvaluator()

        #expect(evaluator.evaluate(makeSnapshot(secondOffset: 0, memoryUsedRatio: 0.95)).map(\.kind) == [.highMemory])
        #expect(evaluator.evaluate(makeSnapshot(secondOffset: 10, memoryUsedRatio: 0.95)).isEmpty)

        evaluator.reset()

        #expect(evaluator.evaluate(makeSnapshot(secondOffset: 11, memoryUsedRatio: 0.95)).map(\.kind) == [.highMemory])
    }
}
