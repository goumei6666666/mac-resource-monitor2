import Foundation
import Testing
@testable import NotchMonitorCore

@Suite("Settings and CollectionProfile Tests")
struct SettingsAndProfileTests {
    @Test("Default MonitorSettings uses 5s polling, hidden idle mode, and slideAndFade animation")
    func testDefaultMonitorSettings() {
        let settings = MonitorSettings.default
        #expect(settings.schemaVersion == MonitorSettings.currentSchemaVersion)
        #expect(settings.pollingInterval == .standard)
        #expect(settings.pollingInterval.seconds == 5.0)
        #expect(settings.idleAppearance == .hidden)
        #expect(settings.expandAnimation == .slideAndFade)
        #expect(settings.compactLeftMetrics == [.cpuPercent, .temperature])
        #expect(settings.compactRightMetrics == [.memoryPercent, .batteryPercent])
        #expect(settings.enabledModules == Set(OptionalMonitorModule.allCases))
        #expect(settings.sensorAvailability == nil)
    }

    @Test("SettingsStore saves and loads MonitorSettings atomically, falling back on missing or corrupt JSON")
    func testSettingsStoreRoundTripAndFallback() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("NotchMonitorTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let fileURL = tempDir.appendingPathComponent("settings.json")
        let store = SettingsStore(fileURL: fileURL)

        // Missing file returns defaults.
        #expect(store.load() == .default)

        // Save custom settings and reload.
        var custom = MonitorSettings.default
        custom.pollingInterval = .fast
        custom.idleAppearance = .minimalHybrid
        custom.expandAnimation = .fadeOnly
        custom.compactLeftMetrics = [.cpuPercent, .gpuPercent]
        custom.compactRightMetrics = [.memoryPercent, .netThroughput]
        custom.enabledModules.remove(.disk)
        custom.sensorAvailability = SensorAvailability(
            ambientLight: true,
            screenBrightness: true,
            hingeAngle: true,
            accelerometer: false,
            gyroscope: false
        )

        try store.save(custom)
        let loaded = store.load()
        #expect(loaded == custom)

        // Corrupt JSON safely falls back to defaults.
        try Data("{ invalid json".utf8).write(to: fileURL)
        #expect(store.load() == .default)
    }

    @Test("Partial JSON decodes cleanly with default fallbacks for missing keys")
    func testPartialJSONDecodesWithDefaults() throws {
        let json = #"{"pollingInterval": 10, "idleAppearance": "minimalBar"}"#
        let decoded = try JSONDecoder().decode(MonitorSettings.self, from: Data(json.utf8))
        #expect(decoded.pollingInterval == .eco)
        #expect(decoded.idleAppearance == .minimalBar)
        #expect(decoded.expandAnimation == .slideAndFade)
        #expect(decoded.compactLeftMetrics == [.cpuPercent, .temperature])
        #expect(decoded.enabledModules == Set(OptionalMonitorModule.allCases))
    }

    @Test("CollectionProfile enforces 10s interval in Low Power Mode and pauses heavy collectors when panel closed")
    func testCollectionProfileLowPowerAndPanelClosed() {
        var settings = MonitorSettings.default
        settings.pollingInterval = .fast // 3s

        // Panel closed, normal power: 3s, processes & sensors & overview-only modules paused.
        let closedNormal = CollectionProfile.resolve(
            settings: settings,
            isLowPowerMode: false,
            isPanelVisible: false,
            activeTab: .overview
        )
        #expect(closedNormal.effectiveInterval == .fast)
        #expect(!closedNormal.collectGPU)
        #expect(!closedNormal.collectDisk)
        #expect(!closedNormal.collectNetwork)
        #expect(!closedNormal.collectProcesses)
        #expect(!closedNormal.collectSensors)

        // Low power mode forces 10s interval regardless of 3s preference.
        let lowPower = CollectionProfile.resolve(
            settings: settings,
            isLowPowerMode: true,
            isPanelVisible: true,
            activeTab: .detailsAndSensors
        )
        #expect(lowPower.effectiveInterval == .eco)
        #expect(lowPower.intervalSeconds == 10.0)
        #expect(lowPower.collectProcesses)
        #expect(lowPower.collectSensors)
    }

    @Test("CollectionProfile respects active tab, compact wing metric overrides, disabled modules, and sensor availability")
    func testCollectionProfileTabAndCustomizationInteractions() {
        var settings = MonitorSettings.default
        settings.compactLeftMetrics = [.cpuPercent, .gpuPercent]
        settings.enabledModules.remove(.disk)
        settings.sensorAvailability = .noneAvailable

        // Panel closed, but GPU is in compact left wing -> GPU still collected.
        let closedWithCompactGPU = CollectionProfile.resolve(
            settings: settings,
            isLowPowerMode: false,
            isPanelVisible: false,
            activeTab: .overview
        )
        #expect(closedWithCompactGPU.collectGPU)
        #expect(!closedWithCompactGPU.collectDisk)
        #expect(!closedWithCompactGPU.collectProcesses)

        // Overview tab open -> GPU & Network collected, Disk disabled, Processes & Sensors paused.
        let overviewOpen = CollectionProfile.resolve(
            settings: settings,
            isLowPowerMode: false,
            isPanelVisible: true,
            activeTab: .overview
        )
        #expect(overviewOpen.collectGPU)
        #expect(!overviewOpen.collectDisk)
        #expect(overviewOpen.collectNetwork)
        #expect(!overviewOpen.collectProcesses)
        #expect(!overviewOpen.collectSensors)

        // Details & Sensors tab open -> Processes collected, Sensors skipped because noneAvailable.
        let detailsOpen = CollectionProfile.resolve(
            settings: settings,
            isLowPowerMode: false,
            isPanelVisible: true,
            activeTab: .detailsAndSensors
        )
        #expect(detailsOpen.collectProcesses)
        #expect(!detailsOpen.collectSensors)
    }
}
