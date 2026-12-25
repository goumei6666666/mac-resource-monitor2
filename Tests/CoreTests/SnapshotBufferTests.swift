import Foundation
import Testing
@testable import NotchMonitorCore

@Suite("SnapshotBuffer Tests")
struct SnapshotBufferTests {
    private static let baseDate = Date(timeIntervalSince1970: 1_700_000_000)

    private func makeSnapshot(secondOffset: Int, cpuTotal: Double = 20.0) -> SystemSnapshot {
        SystemSnapshot(
            timestamp: Self.baseDate.addingTimeInterval(TimeInterval(secondOffset)),
            resources: ResourceMetrics(
                cpuTotal: cpuTotal,
                cpuUser: cpuTotal * 0.75,
                cpuSystem: cpuTotal * 0.25,
                cpuCores: Array(repeating: cpuTotal, count: 8),
                gpuUsage: 10.0,
                memoryUsedRatio: 0.50,
                memoryPressure: .normal,
                swapUsedBytes: 0.0,
                diskReadBps: 0.0,
                diskWriteBps: 0.0,
                netInBps: 0.0,
                netOutBps: 0.0,
                temperatureMax: 50.0,
                batteryPercent: 80.0,
                isCharging: false
            ),
            topCpuProcesses: [],
            topMemProcesses: [],
            sensors: SensorMetrics(
                accelerometer: nil,
                gyroscope: nil,
                ambientLightLux: nil,
                hingeAngleDeg: nil
            ),
            selfLoad: SelfMetrics(cpuPercent: 0.2, memoryBytes: 20_000_000)
        )
    }

    @Test("Empty buffer has nil latest and empty history")
    func testEmptyBufferHasNilLatestAndEmptyHistory() {
        let buffer = SnapshotBuffer()
        #expect(buffer.maxCapacity == 60)
        #expect(buffer.isEmpty)
        #expect(buffer.count == 0)
        #expect(buffer.latest() == nil)
        #expect(buffer.getHistory().isEmpty)
    }

    @Test("Buffer retains up to 60 snapshots in chronological order")
    func testBufferRetainsUpToSixtySnapshotsInOrder() {
        var buffer = SnapshotBuffer()
        for second in 0..<60 {
            buffer.append(makeSnapshot(secondOffset: second, cpuTotal: Double(second)))
        }

        let history = buffer.getHistory()
        #expect(buffer.count == 60)
        #expect(history.count == 60)
        #expect(history.first?.timestamp == Self.baseDate)
        #expect(history.last?.timestamp == Self.baseDate.addingTimeInterval(59))
        #expect(buffer.latest() == history.last)
    }

    @Test("Appending 61st snapshot drops oldest and maintains 60 items")
    func testSixtyFirstSnapshotDropsOldestAndMaintainsSixtyItems() {
        var buffer = SnapshotBuffer()
        for second in 0..<61 {
            buffer.append(makeSnapshot(secondOffset: second, cpuTotal: Double(second)))
        }

        let history = buffer.getHistory()
        #expect(buffer.count == 60)
        #expect(history.count == 60)
        #expect(history.first?.timestamp == Self.baseDate.addingTimeInterval(1))
        #expect(history.last?.timestamp == Self.baseDate.addingTimeInterval(60))
        #expect(buffer.latest()?.timestamp == Self.baseDate.addingTimeInterval(60))
        #expect(history.map(\.resources.cpuTotal) == (1...60).map(Double.init))
    }

    @Test("Buffer maintains chronological order across multiple wrap-arounds")
    func testBufferHandlesMultipleFullWrapArounds() {
        var buffer = SnapshotBuffer()
        for second in 0..<155 {
            buffer.append(makeSnapshot(secondOffset: second, cpuTotal: Double(second)))
        }

        let history = buffer.getHistory()
        #expect(buffer.count == 60)
        #expect(history.count == 60)
        #expect(history.first?.timestamp == Self.baseDate.addingTimeInterval(95))
        #expect(history.last?.timestamp == Self.baseDate.addingTimeInterval(154))
        #expect(buffer.latest() == history.last)
    }

    @Test("Clear resets buffer to empty state")
    func testClearEmptiesBuffer() {
        var buffer = SnapshotBuffer()
        buffer.append(makeSnapshot(secondOffset: 0))
        buffer.append(makeSnapshot(secondOffset: 1))
        buffer.clear()

        #expect(buffer.isEmpty)
        #expect(buffer.count == 0)
        #expect(buffer.latest() == nil)
        #expect(buffer.getHistory().isEmpty)
    }

    @Test("Non-positive capacity clamps safely to 1")
    func testNonPositiveCapacityClampsToOne() {
        var buffer = SnapshotBuffer(capacity: 0)
        #expect(buffer.maxCapacity == 1)

        let first = makeSnapshot(secondOffset: 0)
        let second = makeSnapshot(secondOffset: 1)
        buffer.append(first)
        buffer.append(second)

        #expect(buffer.count == 1)
        #expect(buffer.latest() == second)
        #expect(buffer.getHistory() == [second])
    }
}
