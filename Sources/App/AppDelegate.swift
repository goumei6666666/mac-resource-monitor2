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

/// Runs read-only snapshot collection off the main thread on a dedicated serial queue.
private final class SnapshotWorker: @unchecked Sendable {
    private let queue = DispatchQueue(label: "NotchMonitor.SnapshotCollector", qos: .utility)
    private let useDummySource: Bool
    private var dummyGenerator: DummySnapshotGenerator?
    private var liveCollector: SystemSnapshotCollector?
    private var timer: DispatchSourceTimer?

    init(useDummySource: Bool) {
        self.useDummySource = useDummySource
    }

    func start(interval: TimeInterval = 1.0, onSnapshot: @escaping @Sendable (SystemSnapshot) -> Void) {
        stop()

        queue.async { [weak self] in
            guard let self else { return }
            if self.useDummySource {
                self.dummyGenerator = DummySnapshotGenerator()
            } else {
                self.liveCollector = SystemSnapshotCollector()
            }

            let source = DispatchSource.makeTimerSource(queue: self.queue)
            source.schedule(deadline: .now(), repeating: interval, leeway: .milliseconds(50))
            source.setEventHandler { [weak self] in
                guard let self else { return }
                let now = Date()
                let snapshot: SystemSnapshot?
                if self.useDummySource {
                    snapshot = self.dummyGenerator?.nextSnapshot(at: now)
                } else {
                    snapshot = self.liveCollector?.nextSnapshot(at: now)
                }
                if let snapshot {
                    onSnapshot(snapshot)
                }
            }
            self.timer = source
            source.resume()
        }
    }

    func stop() {
        queue.sync {
            timer?.cancel()
            timer = nil
            liveCollector = nil
            dummyGenerator = nil
        }
    }
}

/// Application lifecycle controller managing the notch compact `NSPanel`,
/// the pinned detail `NSPanel`, and the 1.0-second Read-Only sampling loop.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var compactPanel: NotchOverlayPanel?
    private var pinnedPanel: NotchOverlayPanel?
    private var pinnedHostingView: NSHostingView<PinnedPanelView>?

    private let compactRenderer = NotchCompactRenderer()
    private let pinnedRenderer = PinnedPanelRenderer()
    private var renderers: [any MonitorRenderer] {
        [compactRenderer, pinnedRenderer]
    }

    private let worker: SnapshotWorker
    private var snapshotBuffer = SnapshotBuffer()
    private var alertEvaluator = AlertEvaluator()
    private var alertNotifier: LocalAlertNotifier?
    private var isPinnedPanelVisible = false

    override init() {
        let useDummy = CommandLine.arguments.contains("--dummy")
        self.worker = SnapshotWorker(useDummySource: useDummy)
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        alertNotifier = LocalAlertNotifier()

        setupCompactPanel()
        setupPinnedPanel()
        startPolling()
    }

    func applicationWillTerminate(_ notification: Notification) {
        stopPolling()
        compactPanel?.close()
        pinnedPanel?.close()
    }

    private func setupCompactPanel() {
        let layout = NotchLayout.current()
        let panel = NotchOverlayPanel(
            contentRect: layout.compactPanelFrame,
            level: .statusBar,
            hasShadow: false
        )
        let view = NotchCompactView(
            renderer: compactRenderer,
            notchWidth: layout.notchWidth,
            wingWidth: NotchLayout.wingWidth,
            onTogglePin: { [weak self] in
                self?.togglePinnedPanel()
            },
            onTestNotification: { [weak self] in
                self?.sendTestAlert()
            },
            onQuit: { [weak self] in
                self?.quitApplication()
            }
        )
        let hostingView = NSHostingView(rootView: view)
        hostingView.frame = NSRect(origin: .zero, size: layout.compactPanelFrame.size)
        panel.contentView = hostingView

        compactPanel = panel
        panel.orderFrontRegardless()
    }

    private func setupPinnedPanel() {
        let view = PinnedPanelView(
            renderer: pinnedRenderer,
            onUnpin: { [weak self] in
                self?.setPinnedPanelVisible(false)
            },
            onQuit: { [weak self] in
                self?.quitApplication()
            }
        )
        let hostingView = NSHostingView(rootView: view)
        let fittingSize = hostingView.fittingSize
        let layout = NotchLayout.current()
        let panelFrame = layout.pinnedPanelFrame(for: fittingSize)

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

    private func togglePinnedPanel() {
        setPinnedPanelVisible(!isPinnedPanelVisible)
    }

    private func setPinnedPanelVisible(_ visible: Bool) {
        guard isPinnedPanelVisible != visible else {
            return
        }
        isPinnedPanelVisible = visible
        compactRenderer.isPinned = visible

        let layout = NotchLayout.current()
        if visible {
            repositionPinnedPanel(layout: layout, force: true)
            pinnedPanel?.orderFrontRegardless()
        } else {
            pinnedPanel?.orderOut(nil)
        }
    }

    private func repositionPinnedPanel(layout: NotchLayout, force: Bool = false) {
        guard let panel = pinnedPanel, let hostingView = pinnedHostingView else {
            return
        }
        hostingView.layoutSubtreeIfNeeded()
        let size = NSSize(
            width: PinnedPanelView.preferredWidth,
            height: max(hostingView.fittingSize.height, 320)
        )
        let frame = layout.pinnedPanelFrame(for: size)
        if force || panel.frame != frame {
            panel.setFrame(frame, display: true)
            hostingView.frame = NSRect(origin: .zero, size: frame.size)
        }
    }

    private func startPolling() {
        worker.start(interval: 1.0) { [weak self] snapshot in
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

        if isPinnedPanelVisible {
            repositionPinnedPanel(layout: NotchLayout.current())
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
