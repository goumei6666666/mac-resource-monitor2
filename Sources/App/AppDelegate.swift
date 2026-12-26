import AppKit
import SwiftUI
import NotchMonitorCore
import NotchMonitorCollectors
import NotchMonitorUI

/// Non-activating borderless overlay panel that floats beside or beneath the notch
/// without stealing keyboard focus from the user's active application.
final class NotchOverlayPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    init(contentRect: NSRect, level: NSWindow.Level, hasShadow: Bool) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        self.level = level
        self.isOpaque = false
        self.backgroundColor = .clear
        self.hasShadow = hasShadow
        self.hidesOnDeactivate = false
        self.isMovable = false
        self.collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary,
            .stationary,
            .ignoresCycle
        ]
    }
}

/// Runs read-only snapshot collection and sensor probing off the main thread on a dedicated serial queue.
private final class SnapshotWorker: @unchecked Sendable {
    private let queue = DispatchQueue(label: "NotchMonitor.SnapshotCollector", qos: .utility)
    private let useDummySource: Bool
    private var dummyGenerator: DummySnapshotGenerator?
    private var liveCollector: SystemSnapshotCollector?
    private var timer: DispatchSourceTimer?
    private var activeProfile: CollectionProfile = .full
    private var onSnapshotCallback: (@Sendable (SystemSnapshot) -> Void)?

    init(useDummySource: Bool) {
        self.useDummySource = useDummySource
    }

    func start(
        profile: CollectionProfile,
        onSnapshot: @escaping @Sendable (SystemSnapshot) -> Void
    ) {
        stop()

        queue.async { [weak self] in
            guard let self else { return }
            self.activeProfile = profile
            self.onSnapshotCallback = onSnapshot
            self.ensureCollectorInitialized()
            self.scheduleTimer(interval: profile.intervalSeconds, immediate: true)
        }
    }

    func updateProfile(_ profile: CollectionProfile, triggerImmediate: Bool) {
        queue.async { [weak self] in
            guard let self else { return }
            let intervalChanged = self.activeProfile.intervalSeconds != profile.intervalSeconds
            self.activeProfile = profile

            if intervalChanged {
                self.scheduleTimer(interval: profile.intervalSeconds, immediate: triggerImmediate)
            } else if triggerImmediate {
                self.collectOnce()
            }
        }
    }

    func probeSensorAvailability(completion: @escaping @Sendable (SensorAvailability) -> Void) {
        queue.async { [weak self] in
            guard let self else { return }
            self.ensureCollectorInitialized()
            let availability: SensorAvailability
            if self.useDummySource {
                availability = SensorAvailability(
                    ambientLight: true,
                    screenBrightness: true,
                    hingeAngle: true,
                    accelerometer: false,
                    gyroscope: false
                )
            } else if let liveCollector = self.liveCollector {
                availability = liveCollector.probeSensorAvailability()
            } else {
                availability = .noneAvailable
            }
            completion(availability)
        }
    }

    func stop() {
        queue.sync {
            timer?.cancel()
            timer = nil
            liveCollector = nil
            dummyGenerator = nil
            onSnapshotCallback = nil
        }
    }

    private func ensureCollectorInitialized() {
        if useDummySource {
            if dummyGenerator == nil {
                dummyGenerator = DummySnapshotGenerator()
            }
        } else if liveCollector == nil {
            liveCollector = SystemSnapshotCollector()
        }
    }

    private func scheduleTimer(interval: TimeInterval, immediate: Bool) {
        timer?.cancel()
        let source = DispatchSource.makeTimerSource(queue: queue)
        let deadline: DispatchTime = immediate ? .now() : .now() + interval
        source.schedule(deadline: deadline, repeating: interval, leeway: .milliseconds(100))
        source.setEventHandler { [weak self] in
            self?.collectOnce()
        }
        timer = source
        source.resume()
    }

    private func collectOnce() {
        let now = Date()
        let snapshot: SystemSnapshot?
        if useDummySource {
            snapshot = dummyGenerator?.nextSnapshot(at: now, profile: activeProfile)
        } else {
            snapshot = liveCollector?.nextSnapshot(at: now, profile: activeProfile)
        }
        if let snapshot, let callback = onSnapshotCallback {
            callback(snapshot)
        }
    }
}

/// Application lifecycle controller managing the 3-stage hover notch `NSPanel` (F-3.2),
/// the 3-tab pinned detail `NSPanel` (F-3.3/F-3.5), settings persistence (F-8.2),
/// dynamic polling / Low Power Mode (F-7.1〜F-7.4), initial sensor probe (F-2.5),
/// screen parameter relayout (F-3.6), and reopen toggle (F-10.2).
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private static let hoverGraceDelay: TimeInterval = 0.40

    private var compactPanel: NotchOverlayPanel?
    private var compactHostingView: NSHostingView<NotchCompactView>?
    private var pinnedPanel: NotchOverlayPanel?
    private var pinnedHostingView: NSHostingView<PinnedPanelView>?

    private let compactRenderer = NotchCompactRenderer()
    private let pinnedRenderer = PinnedPanelRenderer()
    private var renderers: [any MonitorRenderer] {
        [compactRenderer, pinnedRenderer]
    }

    private let settingsStore = SettingsStore()
    private let launchAtLoginController = LaunchAtLoginController()
    private var settings: MonitorSettings
    private var currentLayout = NotchLayout.current()

    private let worker: SnapshotWorker
    private var snapshotBuffer = SnapshotBuffer()
    private var alertEvaluator = AlertEvaluator()
    private var alertNotifier: LocalAlertNotifier?

    private var displayPhase: NotchDisplayPhase = .idle
    private var activeTab: DetailPanelTab = .overview
    private var isLowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled

    private var globalMouseMonitor: Any?
    private var localMouseMonitor: Any?
    private var hoverGraceWorkItem: DispatchWorkItem?
    private var powerStateObserver: NSObjectProtocol?
    private var screenParametersObserver: NSObjectProtocol?

    override init() {
        let useDummy = CommandLine.arguments.contains("--dummy")
        self.worker = SnapshotWorker(useDummySource: useDummy)
        self.settings = settingsStore.load()
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        alertNotifier = LocalAlertNotifier()

        currentLayout = NotchLayout.current()
        syncSettingsToRenderers()
        syncLaunchAtLoginState()
        setupCompactPanel()
        setupPinnedPanel()
        installObservers()
        applyDisplayPhase(.idle)

        let initialProfile = resolvedProfile()
        pinnedRenderer.effectivePollingInterval = initialProfile.effectiveInterval
        pinnedRenderer.isLowPowerModeActive = isLowPowerMode
        startPolling(profile: initialProfile)

        if settings.sensorAvailability == nil {
            runSensorAvailabilityProbe()
        }
    }

    /// Re-clicking the app icon in Dock, Finder, or Spotlight toggles the pinned detail panel (F-10.2).
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        togglePinnedPanel()
        return false
    }

    func applicationWillTerminate(_ notification: Notification) {
        cancelHoverGraceTimer()
        removeObservers()
        stopPolling()
        compactPanel?.close()
        pinnedPanel?.close()
    }

    // MARK: - Panel Setup

    private func setupCompactPanel() {
        let panel = NotchOverlayPanel(
            contentRect: currentLayout.compactPanelFrame,
            level: .statusBar,
            hasShadow: false
        )
        let view = makeCompactView(for: currentLayout)
        let hostingView = NSHostingView(rootView: view)
        hostingView.frame = NSRect(origin: .zero, size: currentLayout.compactPanelFrame.size)
        panel.contentView = hostingView

        compactHostingView = hostingView
        compactPanel = panel
        panel.orderFrontRegardless()
    }

    private func makeCompactView(for layout: NotchLayout) -> NotchCompactView {
        NotchCompactView(
            renderer: compactRenderer,
            notchWidth: layout.notchWidth,
            wingWidth: NotchLayout.wingWidth,
            onTogglePin: { [weak self] in
                self?.togglePinnedPanel()
            },
            onOpenSettings: { [weak self] in
                self?.openSettingsTab()
            },
            onToggleLaunchAtLogin: { [weak self] in
                self?.toggleLaunchAtLogin()
            },
            onTestNotification: { [weak self] in
                self?.sendTestAlert()
            },
            onQuit: { [weak self] in
                self?.quitApplication()
            }
        )
    }

    private func setupPinnedPanel() {
        let view = PinnedPanelView(
            renderer: pinnedRenderer,
            onUnpin: { [weak self] in
                self?.setPinnedPanelVisible(false)
            },
            onSelectTab: { [weak self] tab in
                self?.selectTab(tab)
            },
            onUpdateSettings: { [weak self] updated in
                self?.updateSettings(updated)
            },
            onRedetectSensors: { [weak self] in
                self?.runSensorAvailabilityProbe()
            },
            onOpenLoginItemsSettings: { [weak self] in
                self?.launchAtLoginController.openSystemSettingsLoginItems()
            },
            onQuit: { [weak self] in
                self?.quitApplication()
            }
        )
        let hostingView = NSHostingView(rootView: view)
        let fittingSize = hostingView.fittingSize
        let panelFrame = currentLayout.pinnedPanelFrame(for: fittingSize)

        let panel = NotchOverlayPanel(
            contentRect: panelFrame,
            level: .floating,
            hasShadow: true
        )
        hostingView.frame = NSRect(origin: .zero, size: panelFrame.size)
        panel.contentView = hostingView

        pinnedHostingView = hostingView
        pinnedPanel = panel
    }

    // MARK: - Observers (Hover F-3.2, Low Power F-7.4, Screen Parameters F-3.6)

    private func installObservers() {
        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: .mouseMoved) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.handleMouseMoved()
            }
        }
        localMouseMonitor = NSEvent.addLocalMonitorForEvents(matching: .mouseMoved) { [weak self] event in
            self?.handleMouseMoved()
            return event
        }

        powerStateObserver = NotificationCenter.default.addObserver(
            forName: Notification.Name.NSProcessInfoPowerStateDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.handlePowerStateChanged()
            }
        }

        screenParametersObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.handleScreenParametersChanged()
            }
        }
    }

    private func removeObservers() {
        if let globalMouseMonitor {
            NSEvent.removeMonitor(globalMouseMonitor)
            self.globalMouseMonitor = nil
        }
        if let localMouseMonitor {
            NSEvent.removeMonitor(localMouseMonitor)
            self.localMouseMonitor = nil
        }
        if let powerStateObserver {
            NotificationCenter.default.removeObserver(powerStateObserver)
            self.powerStateObserver = nil
        }
        if let screenParametersObserver {
            NotificationCenter.default.removeObserver(screenParametersObserver)
            self.screenParametersObserver = nil
        }
    }

    private func handleMouseMoved() {
        guard displayPhase != .pinnedOpen else {
            return
        }

        let mouseLocation = NSEvent.mouseLocation
        switch displayPhase {
        case .idle:
            if currentLayout.notchHoverTriggerRect.contains(mouseLocation) {
                cancelHoverGraceTimer()
                applyDisplayPhase(.hoverExpanded)
            }
        case .hoverExpanded:
            if currentLayout.expandedHoverRect.contains(mouseLocation) {
                cancelHoverGraceTimer()
            } else {
                scheduleHoverGraceCollapse()
            }
        case .pinnedOpen:
            break
        }
    }

    private func scheduleHoverGraceCollapse() {
        guard hoverGraceWorkItem == nil else {
            return
        }
        let workItem = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.hoverGraceWorkItem = nil
            guard self.displayPhase == .hoverExpanded else { return }
            if !self.currentLayout.expandedHoverRect.contains(NSEvent.mouseLocation) {
                self.applyDisplayPhase(.idle)
            }
        }
        hoverGraceWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.hoverGraceDelay, execute: workItem)
    }

    private func cancelHoverGraceTimer() {
        hoverGraceWorkItem?.cancel()
        hoverGraceWorkItem = nil
    }

    private func applyDisplayPhase(_ nextPhase: NotchDisplayPhase) {
        displayPhase = nextPhase
        compactRenderer.displayPhase = nextPhase
        compactPanel?.ignoresMouseEvents = (nextPhase == .idle)
        if nextPhase != .idle {
            syncLaunchAtLoginState()
        }
    }

    private func handlePowerStateChanged() {
        let lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        guard lowPower != isLowPowerMode else {
            return
        }
        isLowPowerMode = lowPower
        pinnedRenderer.isLowPowerModeActive = lowPower
        refreshCollectionProfile(triggerImmediate: false)
    }

    private func handleScreenParametersChanged() {
        currentLayout = NotchLayout.current()
        if let compactPanel, let compactHostingView {
            compactPanel.setFrame(currentLayout.compactPanelFrame, display: true)
            compactHostingView.rootView = makeCompactView(for: currentLayout)
            compactHostingView.frame = NSRect(origin: .zero, size: currentLayout.compactPanelFrame.size)
        }
        if displayPhase == .pinnedOpen {
            repositionPinnedPanel(force: true)
        }
    }

    // MARK: - Pinned Panel, Tabs, Settings & Sensor Probe

    private func togglePinnedPanel() {
        setPinnedPanelVisible(displayPhase != .pinnedOpen)
    }

    private func openSettingsTab() {
        activeTab = .settings
        pinnedRenderer.activeTab = .settings
        setPinnedPanelVisible(true)
        repositionPinnedPanel(force: true)
        refreshCollectionProfile(triggerImmediate: false)
    }

    private func setPinnedPanelVisible(_ visible: Bool) {
        let currentlyVisible = (displayPhase == .pinnedOpen)
        guard currentlyVisible != visible else {
            return
        }

        cancelHoverGraceTimer()
        if visible {
            applyDisplayPhase(.pinnedOpen)
            repositionPinnedPanel(force: true)
            pinnedPanel?.orderFrontRegardless()
            refreshCollectionProfile(triggerImmediate: true)
        } else {
            pinnedPanel?.orderOut(nil)
            let nextPhase: NotchDisplayPhase = currentLayout.expandedHoverRect.contains(NSEvent.mouseLocation)
                ? .hoverExpanded
                : .idle
            applyDisplayPhase(nextPhase)
            refreshCollectionProfile(triggerImmediate: false)
        }
    }

    private func selectTab(_ tab: DetailPanelTab) {
        guard activeTab != tab else {
            return
        }
        activeTab = tab
        pinnedRenderer.activeTab = tab
        repositionPinnedPanel(force: true)
        let needsImmediateFetch = (tab == .detailsAndSensors || tab == .overview)
        refreshCollectionProfile(triggerImmediate: needsImmediateFetch)
    }

    private func updateSettings(_ updated: MonitorSettings) {
        guard updated != settings else {
            return
        }
        settings = updated
        try? settingsStore.save(updated)
        syncSettingsToRenderers()
        if displayPhase == .pinnedOpen {
            repositionPinnedPanel(force: true)
        }
        refreshCollectionProfile(triggerImmediate: true)
    }

    private func runSensorAvailabilityProbe() {
        worker.probeSensorAvailability { [weak self] availability in
            Task { @MainActor [weak self] in
                guard let self else { return }
                var updated = self.settings
                updated.sensorAvailability = availability
                self.settings = updated
                try? self.settingsStore.save(updated)
                self.syncSettingsToRenderers()
                if self.displayPhase == .pinnedOpen {
                    self.repositionPinnedPanel(force: true)
                }
                self.refreshCollectionProfile(triggerImmediate: self.displayPhase == .pinnedOpen && self.activeTab == .detailsAndSensors)
            }
        }
    }

    private func syncSettingsToRenderers() {
        compactRenderer.settings = settings
        pinnedRenderer.settings = settings
    }

    private func syncLaunchAtLoginState() {
        let available = launchAtLoginController.isAvailable
        compactRenderer.isLaunchAtLoginAvailable = available
        compactRenderer.isLaunchAtLoginEnabled = available && (launchAtLoginController.currentStatus() == .enabled)
    }

    private func toggleLaunchAtLogin() {
        let outcome = launchAtLoginController.toggle()
        compactRenderer.isLaunchAtLoginAvailable = launchAtLoginController.isAvailable
        compactRenderer.isLaunchAtLoginEnabled = outcome.isEnabled
        pinnedRenderer.showNotice(outcome.notice)

        if let notice = outcome.notice {
            alertNotifier?.deliverNotice(notice)
            setPinnedPanelVisible(true)
            repositionPinnedPanel(force: true)
        } else if displayPhase == .pinnedOpen {
            repositionPinnedPanel(force: true)
        }
    }

    private func resolvedProfile() -> CollectionProfile {
        CollectionProfile.resolve(
            settings: settings,
            isLowPowerMode: isLowPowerMode,
            isPanelVisible: displayPhase == .pinnedOpen,
            activeTab: activeTab
        )
    }

    private func refreshCollectionProfile(triggerImmediate: Bool) {
        let profile = resolvedProfile()
        pinnedRenderer.effectivePollingInterval = profile.effectiveInterval
        pinnedRenderer.isLowPowerModeActive = isLowPowerMode
        worker.updateProfile(profile, triggerImmediate: triggerImmediate)
    }

    private func repositionPinnedPanel(force: Bool = false) {
        guard let panel = pinnedPanel, let hostingView = pinnedHostingView else {
            return
        }
        hostingView.layoutSubtreeIfNeeded()
        let size = NSSize(
            width: PinnedPanelView.preferredWidth,
            height: max(hostingView.fittingSize.height, 260)
        )
        let frame = currentLayout.pinnedPanelFrame(for: size)
        if force || panel.frame != frame {
            panel.setFrame(frame, display: true)
            hostingView.frame = NSRect(origin: .zero, size: frame.size)
        }
    }

    // MARK: - Polling & Alerts

    private func startPolling(profile: CollectionProfile) {
        worker.start(profile: profile) { [weak self] snapshot in
            Task { @MainActor [weak self] in
                self?.handleSnapshot(snapshot)
            }
        }
    }

    private func stopPolling() {
        worker.stop()
    }

    private func handleSnapshot(_ snapshot: SystemSnapshot) {
        snapshotBuffer.append(snapshot)
        let alerts = alertEvaluator.evaluate(snapshot)
        if !alerts.isEmpty {
            alertNotifier?.deliver(alerts)
            if let lastAlert = alerts.last {
                pinnedRenderer.recordAlert(lastAlert)
            }
        }

        let history = snapshotBuffer.getHistory()
        for renderer in renderers {
            renderer.render(latest: snapshot, history: history)
        }

        if displayPhase == .pinnedOpen {
            repositionPinnedPanel()
        }
    }

    private func sendTestAlert() {
        let testEvent = AlertEvent(
            kind: .highCPU,
            timestamp: Date(),
            title: "Notch Monitor Test Alert",
            message: "ローカル通知とアラート表示の動作確認です（F-1.5）。"
        )
        alertNotifier?.deliver([testEvent])
        pinnedRenderer.recordAlert(testEvent)
    }

    private func quitApplication() {
        stopPolling()
        NSApp.terminate(nil)
    }
}
