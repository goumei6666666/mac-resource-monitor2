import SwiftUI
import NotchMonitorCore

/// Apple Native Glass notch-flanking compact view supporting 3-stage hover reveal (F-3.1, F-3.2, F-3.4).
/// Idle modes: `hidden`, `minimalBar`, `minimalIcon`, `minimalHybrid`.
/// Strictly consumes `NotchCompactRenderer` (`SystemSnapshot` + `MonitorSettings`) with zero OS API access (F-5.1).
public struct NotchCompactView: View {
    @ObservedObject private var renderer: NotchCompactRenderer
    private let notchWidth: CGFloat
    private let wingWidth: CGFloat
    private let onTogglePin: () -> Void
    private let onOpenSettings: (() -> Void)?
    private let onToggleLaunchAtLogin: (() -> Void)?
    private let onTestNotification: (() -> Void)?
    private let onQuit: () -> Void

    public init(
        renderer: NotchCompactRenderer,
        notchWidth: CGFloat,
        wingWidth: CGFloat,
        onTogglePin: @escaping () -> Void,
        onOpenSettings: (() -> Void)? = nil,
        onToggleLaunchAtLogin: (() -> Void)? = nil,
        onTestNotification: (() -> Void)? = nil,
        onQuit: @escaping () -> Void
    ) {
        self.renderer = renderer
        self.notchWidth = notchWidth
        self.wingWidth = wingWidth
        self.onTogglePin = onTogglePin
        self.onOpenSettings = onOpenSettings
        self.onToggleLaunchAtLogin = onToggleLaunchAtLogin
        self.onTestNotification = onTestNotification
        self.onQuit = onQuit
    }

    public var body: some View {
        let isExpanded = renderer.areWingsVisible
        let isSlide = renderer.settings.expandAnimation == .slideAndFade
        let revealAnimation: Animation = isSlide
            ? .easeOut(duration: 0.20)
            : .easeOut(duration: 0.15)

        HStack(spacing: 0) {
            ZStack(alignment: .trailing) {
                if !isExpanded && renderer.settings.idleAppearance != .hidden {
                    minimalIdleCapsule(side: .left)
                        .transition(.opacity)
                }

                wingButton(alignment: .trailing) {
                    wingMetricsContent(renderer.settings.compactLeftMetrics)
                }
                .opacity(isExpanded ? 1.0 : 0.0)
                .offset(x: (!isExpanded && isSlide) ? 16 : 0)
                .scaleEffect((!isExpanded && isSlide) ? 0.95 : 1.0, anchor: .trailing)
                .allowsHitTesting(isExpanded)
            }
            .frame(width: wingWidth, alignment: .trailing)

            Color.clear
                .frame(width: notchWidth)
                .allowsHitTesting(false)

            ZStack(alignment: .leading) {
                if !isExpanded && renderer.settings.idleAppearance != .hidden {
                    minimalIdleCapsule(side: .right)
                        .transition(.opacity)
                }

                wingButton(alignment: .leading) {
                    wingMetricsContent(renderer.settings.compactRightMetrics)
                }
                .opacity(isExpanded ? 1.0 : 0.0)
                .offset(x: (!isExpanded && isSlide) ? -16 : 0)
                .scaleEffect((!isExpanded && isSlide) ? 0.95 : 1.0, anchor: .leading)
                .allowsHitTesting(isExpanded)
            }
            .frame(width: wingWidth, alignment: .leading)
        }
        .frame(maxHeight: .infinity)
        .animation(revealAnimation, value: isExpanded)
        .environment(\.colorScheme, .dark)
    }

    private enum WingSide {
        case left
        case right
    }

    @ViewBuilder
    private func minimalIdleCapsule(side: WingSide) -> some View {
        let resources = renderer.latestSnapshot?.resources
        let ratio: Double = side == .left
            ? normalizedRatio((resources?.cpuTotal ?? 0.0) / 100.0)
            : normalizedRatio(resources?.memoryUsedRatio ?? 0.0)
        let color: Color = side == .left
            ? cpuColor(resources?.cpuTotal)
            : memoryColor(resources)
        let symbolName = side == .left ? "cpu" : "memorychip"

        HStack(spacing: 5) {
            switch renderer.settings.idleAppearance {
            case .hidden:
                EmptyView()
            case .minimalBar:
                minimalRatioBar(ratio: ratio, color: color, alignTrailing: side == .left)
            case .minimalIcon:
                PulsingMiniIcon(symbolName: symbolName, color: color, intensity: ratio)
            case .minimalHybrid:
                if side == .left {
                    minimalRatioBar(ratio: ratio, color: color, alignTrailing: true, width: 26)
                    PulsingMiniIcon(symbolName: symbolName, color: color, intensity: ratio)
                } else {
                    PulsingMiniIcon(symbolName: symbolName, color: color, intensity: ratio)
                    minimalRatioBar(ratio: ratio, color: color, alignTrailing: false, width: 26)
                }
            }
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 4)
        .background(
            Capsule()
                .fill(.ultraThinMaterial)
                .overlay(Capsule().fill(Color(red: 0.08, green: 0.09, blue: 0.12).opacity(0.55)))
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.15), lineWidth: 0.75))
        )
        .padding(.horizontal, 5)
        .allowsHitTesting(false)
    }

    private func minimalRatioBar(
        ratio: Double,
        color: Color,
        alignTrailing: Bool,
        width: CGFloat = 34
    ) -> some View {
        ZStack(alignment: alignTrailing ? .trailing : .leading) {
            Capsule()
                .fill(Color.white.opacity(0.18))
            Capsule()
                .fill(color)
                .frame(width: max(3, width * ratio))
        }
        .frame(width: width, height: 5)
    }

    @ViewBuilder
    private func wingButton<Content: View>(
        alignment: Alignment,
        @ViewBuilder content: () -> Content
    ) -> some View {
        Button(action: onTogglePin) {
            content()
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white.opacity(0.95))
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(
                    Capsule()
                        .fill(.ultraThinMaterial)
                        .overlay(
                            Capsule()
                                .fill(Color(red: 0.08, green: 0.09, blue: 0.12).opacity(0.62))
                        )
                        .overlay(
                            Capsule()
                                .strokeBorder(
                                    renderer.isPinned ? Color.cyan.opacity(0.75) : Color.white.opacity(0.18),
                                    lineWidth: 0.8
                                )
                        )
                )
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity, alignment: alignment)
        .padding(.horizontal, 4)
        .contentShape(Rectangle())
        .contextMenu {
            Button(renderer.isPinned ? "詳細パネルを固定解除" : "詳細パネルをピン留め表示") {
                onTogglePin()
            }
            if let onOpenSettings {
                Button("設定を開く") {
                    onOpenSettings()
                }
            }
            if renderer.isLaunchAtLoginAvailable, let onToggleLaunchAtLogin {
                Toggle(
                    "ログイン時に自動起動",
                    isOn: Binding(
                        get: { renderer.isLaunchAtLoginEnabled },
                        set: { _ in onToggleLaunchAtLogin() }
                    )
                )
            }
            if let onTestNotification {
                Button("テスト通知を送信") {
                    onTestNotification()
                }
            }
            Divider()
            Button("Notch Monitor を終了") {
                onQuit()
            }
        }
    }

    @ViewBuilder
    private func wingMetricsContent(_ metrics: [CompactMetricKind]) -> some View {
        let first = metrics.first ?? .cpuPercent
        let second = metrics.count > 1 ? metrics[1] : .temperature
        HStack(spacing: 5) {
            metricSlotView(first)
            Text("|")
                .foregroundStyle(.white.opacity(0.30))
            metricSlotView(second)
        }
        .lineLimit(1)
    }

    @ViewBuilder
    private func metricSlotView(_ kind: CompactMetricKind) -> some View {
        let resources = renderer.latestSnapshot?.resources
        switch kind {
        case .cpuPercent:
            HStack(spacing: 3) {
                Text("CPU")
                    .foregroundStyle(.white.opacity(0.62))
                Text(MetricFormatters.wholePercent(resources?.cpuTotal))
                    .foregroundStyle(cpuColor(resources?.cpuTotal))
            }
        case .temperature:
            Text(MetricFormatters.celsius(resources?.temperatureMax))
                .foregroundStyle(temperatureColor(resources?.temperatureMax))
        case .memoryPercent:
            HStack(spacing: 3) {
                Text("MEM")
                    .foregroundStyle(.white.opacity(0.62))
                Text(MetricFormatters.wholePercent(resources?.memoryUsedPercent))
                    .foregroundStyle(memoryColor(resources))
            }
        case .batteryPercent:
            HStack(spacing: 2) {
                if resources?.isCharging == true {
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 9))
                        .foregroundStyle(.green)
                }
                Text(MetricFormatters.wholePercent(resources?.batteryPercent))
                    .foregroundStyle(batteryColor(resources))
            }
        case .gpuPercent:
            HStack(spacing: 3) {
                Text("GPU")
                    .foregroundStyle(.white.opacity(0.62))
                Text(MetricFormatters.wholePercent(resources?.gpuUsage))
                    .foregroundStyle(.mint)
            }
        case .netThroughput:
            HStack(spacing: 2) {
                Text("↓")
                    .foregroundStyle(.white.opacity(0.62))
                Text(MetricFormatters.compactThroughput(resources?.netInBps))
                    .foregroundStyle(.white.opacity(0.95))
            }
        case .diskThroughput:
            HStack(spacing: 2) {
                Text("IO")
                    .foregroundStyle(.white.opacity(0.62))
                let combined = resources.map { $0.diskReadBps + $0.diskWriteBps }
                Text(MetricFormatters.compactThroughput(combined))
                    .foregroundStyle(.white.opacity(0.95))
            }
        }
    }

    private func normalizedRatio(_ raw: Double) -> Double {
        guard raw.isFinite else { return 0.0 }
        return min(max(raw, 0.0), 1.0)
    }

    private func cpuColor(_ cpu: Double?) -> Color {
        guard let cpu, cpu.isFinite else { return .white.opacity(0.6) }
        if cpu >= 90 { return .red }
        if cpu >= 75 { return .orange }
        return .cyan
    }

    private func temperatureColor(_ temp: Double?) -> Color {
        guard let temp, temp.isFinite else { return .white.opacity(0.6) }
        if temp >= 95 { return .red }
        if temp >= 80 { return .orange }
        return .white.opacity(0.95)
    }

    private func memoryColor(_ resources: ResourceMetrics?) -> Color {
        guard let resources else { return .white.opacity(0.6) }
        if resources.memoryPressure == .critical || resources.memoryUsedRatio >= 0.90 {
            return .red
        }
        if resources.memoryPressure == .warning || resources.memoryUsedRatio >= 0.80 {
            return .orange
        }
        return Color(red: 0.40, green: 0.67, blue: 1.0)
    }

    private func batteryColor(_ resources: ResourceMetrics?) -> Color {
        guard let resources, let percent = resources.batteryPercent, percent.isFinite else {
            return .white.opacity(0.6)
        }
        if !resources.isCharging && percent <= 20 {
            return .red
        }
        return .white.opacity(0.95)
    }
}

/// Subtle load-reactive pulsing SF Symbol used in `minimalIcon` and `minimalHybrid` idle modes (F-3.2).
/// Uses `TimelineView` instead of `@State` so it compiles cleanly under Swift CommandLineTools.
private struct PulsingMiniIcon: View {
    let symbolName: String
    let color: Color
    let intensity: Double

    private var pulseFrequencyHz: Double {
        0.45 + min(max(intensity, 0.0), 1.0) * 1.15
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.08)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let wave = 0.5 + 0.5 * sin(t * pulseFrequencyHz * 2.0 * .pi)
            let scale = 0.94 + wave * 0.20
            let opacity = 0.72 + wave * 0.28

            Image(systemName: symbolName)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(color)
                .scaleEffect(scale)
                .opacity(opacity)
        }
    }
}
