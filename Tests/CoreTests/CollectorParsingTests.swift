import Foundation
import Testing
@testable import NotchMonitorCore
@testable import NotchMonitorCollectors
@testable import NotchMonitorUI

@Suite("Collector Parsing Tests")
struct CollectorParsingTests {
    @Test("Missing GPU reading returns nil rather than zero")
    func testMissingGPUReadingDoesNotDisplayZero() {
        #expect(GPUMetricsCollector.parseUtilization(from: [:]) == nil)
        #expect(GPUMetricsCollector.parseUtilization(from: ["OtherKey": 42]) == nil)
    }

    @Test("Measured zero GPU reading returns 0.0")
    func testMeasuredZeroGPUReadingReturnsZero() {
        #expect(GPUMetricsCollector.parseUtilization(from: ["Device Utilization %": 0]) == 0.0)
    }

    @Test("GPU reading falls back to Renderer Utilization and clamps/rejects invalid values")
    func testGPUReadingFallbackAndValidation() {
        #expect(GPUMetricsCollector.parseUtilization(from: ["Renderer Utilization %": 37]) == 37.0)
        #expect(GPUMetricsCollector.parseUtilization(from: ["Device Utilization %": 120]) == 100.0)
        #expect(GPUMetricsCollector.parseUtilization(from: ["Device Utilization %": -5]) == nil)
        #expect(GPUMetricsCollector.parseUtilization(from: ["Device Utilization %": Double.nan]) == nil)
    }

    @Test("Lid angle HID feature report parses normal, measured zero, and invalid payloads")
    func testLidAngleReportParsing() {
        #expect(SensorMetricsCollector.parseLidAngleReport([1, 108, 0]) == 108.0)
        #expect(SensorMetricsCollector.parseLidAngleReport([1, 0, 0]) == 0.0)
        #expect(SensorMetricsCollector.parseLidAngleReport([1, 108]) == nil)
        #expect(SensorMetricsCollector.parseLidAngleReport([1, 0xFF, 0x05]) == nil)
    }

    @Test("Maximum valid temperature filters out-of-range and non-finite readings")
    func testMaximumValidTemperatureFiltersInvalidReadings() {
        #expect(TemperatureMetricsCollector.maximumValidTemperature(from: []) == nil)
        #expect(TemperatureMetricsCollector.maximumValidTemperature(from: [.nan, .infinity, -10.0, 0.0, 200.0]) == nil)
        #expect(TemperatureMetricsCollector.maximumValidTemperature(from: [35.5, 51.85, .nan, 250.0, 42.0]) == 51.85)
    }

    @Test("CPU sample calculation reorders Apple Silicon P/E cores and handles zero delta")
    func testCPUSampleCalculation() {
        // 4 E-cores (0..<4) at 25% load, 4 P-cores (4..<8) at 75% load.
        let prev = Array(repeating: CPUMetricsCollector.CoreTicks(user: 100, system: 100, idle: 100, nice: 0), count: 8)
        let eCore = CPUMetricsCollector.CoreTicks(user: 120, system: 105, idle: 175, nice: 0)
        let pCore = CPUMetricsCollector.CoreTicks(user: 160, system: 115, idle: 125, nice: 0)
        let curr = Array(repeating: eCore, count: 4) + Array(repeating: pCore, count: 4)

        let sample = CPUMetricsCollector.computeSample(
            previous: prev,
            current: curr,
            performanceCoreCount: 4,
            efficiencyCoreCount: 4
        )

        #expect(sample.cores.count == 8)
        #expect(sample.performanceCoreCount == 4)
        #expect(abs(sample.total - 50.0) < 0.01)
        #expect(abs(sample.user - 40.0) < 0.01)
        #expect(abs(sample.system - 10.0) < 0.01)
        // First 4 should be P-cores (75%), next 4 should be E-cores (25%).
        #expect(abs(sample.cores[0] - 75.0) < 0.01)
        #expect(abs(sample.cores[4] - 25.0) < 0.01)

        // Identical ticks (zero delta) must yield 0.0, never NaN.
        let zeroDelta = CPUMetricsCollector.computeSample(
            previous: prev,
            current: prev,
            performanceCoreCount: 4,
            efficiencyCoreCount: 4
        )
        #expect(zeroDelta.total == 0.0)
        #expect(zeroDelta.total.isFinite)
    }

    @Test("Memory pressure level mapping covers normal, warning, critical, and missing")
    func testMemoryPressureLevelParsing() {
        #expect(MemoryMetricsCollector.parsePressureLevel(nil) == .normal)
        #expect(MemoryMetricsCollector.parsePressureLevel(1) == .normal)
        #expect(MemoryMetricsCollector.parsePressureLevel(2) == .warning)
        #expect(MemoryMetricsCollector.parsePressureLevel(4) == .critical)
    }

    @Test("Formatters distinguish missing and invalid readings from measured zero")
    func testFormattersDistinguishMissingAndInvalidFromMeasuredZero() {
        #expect(MetricFormatters.wholePercent(nil) == "--%")
        #expect(MetricFormatters.wholePercent(.nan) == "--%")
        #expect(MetricFormatters.wholePercent(0.0) == "0%")

        #expect(MetricFormatters.celsius(nil) == "--°C")
        #expect(MetricFormatters.celsius(.infinity) == "--°C")
        #expect(MetricFormatters.celsius(0.0) == "0°C")

        #expect(MetricFormatters.degrees(nil) == "N/A")
        #expect(MetricFormatters.degrees(0.0) == "0°")
        #expect(MetricFormatters.degrees(108.0) == "108°")

        #expect(MetricFormatters.storageSummary(usedBytes: nil, totalBytes: 256_000_000_000) == nil)
        #expect(MetricFormatters.storageSummary(usedBytes: 128_000_000_000, totalBytes: 256_000_000_000) == "128/256 GB")

        #expect(MetricFormatters.uptime(nil) == "--")
        #expect(MetricFormatters.uptime(900) == "15m")
        #expect(MetricFormatters.uptime(7_500) == "2h 5m")
        #expect(MetricFormatters.uptime(93_600) == "1d 2h")
    }
}
