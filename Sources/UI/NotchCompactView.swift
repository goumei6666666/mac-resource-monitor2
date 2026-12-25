import SwiftUI
import NotchMonitorCore

/// Compact always-visible view flanking the M2 MacBook Air hardware notch (F-3.1).
/// Left wing: CPU % | Max Temp (°C). Right wing: MEM % | Battery %.
/// Strictly consumes `NotchCompactRenderer` (`SystemSnapshot`) with zero OS API access (F-5.1).
public struct NotchCompactView: View {
    @ObservedObject private var renderer: NotchCompactRenderer
    private let notchWidth: CGFloat
    private let wingWidth: CGFloat
    private let onTogglePin: () -> Void
    private let onTestNotification: (() -> Void)?
    private let onQuit: () -> Void

    public init(
        renderer: NotchCompactRenderer,
        notchWidth: CGFloat,
        wingWidth: CGFloat,
        onTogglePin: @escaping () -> Void,
        onTestNotification: (() -> Void)? = nil,
        onQuit: @escaping () -> Void
    ) {
        self.renderer = renderer
        self.notchWidth = notchWidth
        self.wingWidth = wingWidth
        self.onTogglePin = onTogglePin
        self.onTestNotification = onTestNotification
        self.onQuit = onQuit
    }

    public var body: some View {
        HStack(spacing: 0) {
            wingButton(alignment: .trailing) {
                leftWingContent
            }
            .frame(width: wingWidth)

            Color.clear
                .frame(width: notchWidth)
                .allowsHitTesting(false)

            wingButton(alignment: .leading) {
                rightWingContent
            }
            .frame(width: wingWidth)
        }
        .frame(maxHeight: .infinity)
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
                .foregroundStyle(.white.opacity(0.94))
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(
                    Capsule()
                        .fill(Color.black.opacity(0.78))
                        .overlay(
                            Capsule()
                                .strokeBorder(
                                    renderer.isPinned ? Color.accentColor.opacity(0.75) : Color.white.opacity(0.16),
                                    lineWidth: 0.75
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

    private var leftWingContent: some View {
        let resources = renderer.latestSnapshot?.resources
        return HStack(spacing: 5) {
            Text("CPU")
                .foregroundStyle(.white.opacity(0.65))
            Text(MetricFormatters.wholePercent(resources?.cpuTotal))
                .foregroundStyle(cpuColor(resources?.cpuTotal))
            dividerDot
            Text(MetricFormatters.celsius(resources?.temperatureMax))
                .foregroundStyle(temperatureColor(resources?.temperatureMax))
        }
        .lineLimit(1)
    }

    private var rightWingContent: some View {
        let resources = renderer.latestSnapshot?.resources
        return HStack(spacing: 5) {
            Text("MEM")
                .foregroundStyle(.white.opacity(0.65))
            Text(MetricFormatters.wholePercent(resources?.memoryUsedPercent))
                .foregroundStyle(memoryColor(resources))
            dividerDot
            HStack(spacing: 2) {
                if resources?.isCharging == true {
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 9))
                        .foregroundStyle(.green)
                }
                Text(MetricFormatters.wholePercent(resources?.batteryPercent))
                    .foregroundStyle(batteryColor(resources))
            }
        }
        .lineLimit(1)
    }

    private var dividerDot: some View {
        Text("|")
            .foregroundStyle(.white.opacity(0.32))
    }

    private func cpuColor(_ cpu: Double?) -> Color {
        guard let cpu, cpu.isFinite else { return .white.opacity(0.6) }
        if cpu >= 90 { return .red }
        if cpu >= 70 { return .orange }
        return .white.opacity(0.95)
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
        return .white.opacity(0.95)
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
