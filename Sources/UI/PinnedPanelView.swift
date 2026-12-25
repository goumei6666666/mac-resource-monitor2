import SwiftUI
import NotchMonitorCore

/// Pinned detailed monitoring panel displayed directly beneath the notch (F-3.5).
/// Strictly consumes `PinnedPanelRenderer` (`SystemSnapshot` + 60s history) with zero OS API access (F-5.1).
public struct PinnedPanelView: View {
    public static let preferredWidth: CGFloat = 368

    @ObservedObject private var renderer: PinnedPanelRenderer
    private let onUnpin: () -> Void
    private let onQuit: () -> Void

    public init(
        renderer: PinnedPanelRenderer,
        onUnpin: @escaping () -> Void,
        onQuit: @escaping () -> Void
    ) {
        self.renderer = renderer
        self.onUnpin = onUnpin
        self.onQuit = onQuit
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            headerSection
            if let alert = renderer.latestAlert {
                alertBanner(alert)
            }
            Divider().overlay(Color.white.opacity(0.14))

            if let snapshot = renderer.latestSnapshot {
                resourcesSection(snapshot.resources)
                Divider().overlay(Color.white.opacity(0.14))
                historySection(renderer.history)
                Divider().overlay(Color.white.opacity(0.14))
                processesSection(
                    topCpu: Array(snapshot.topCpuProcesses.prefix(5)),
                    topMem: Array(snapshot.topMemProcesses.prefix(5))
                )
                Divider().overlay(Color.white.opacity(0.14))
                sensorsSection(snapshot.sensors)
            } else {
                Text("Waiting for snapshot...")
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.65))
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 24)
            }
        }
        .padding(14)
        .frame(width: Self.preferredWidth)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(red: 0.08, green: 0.09, blue: 0.11).opacity(0.97))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.16), lineWidth: 1)
                )
        )
        .foregroundStyle(.white)
        .font(.system(size: 11, design: .rounded))
        .monospacedDigit()
    }

    private var headerSection: some View {
        HStack(spacing: 8) {
            Button(action: onUnpin) {
                Label("固定解除", systemImage: "pin.slash.fill")
                    .font(.system(size: 10.5, weight: .semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        Capsule()
                            .fill(Color.white.opacity(0.12))
                    )
            }
            .buttonStyle(.plain)

            Text("Notch Monitor")
                .font(.system(size: 12, weight: .semibold))

            Spacer()

            if let selfLoad = renderer.latestSnapshot?.selfLoad {
                Text(
                    "App: \(MetricFormatters.oneDecimalPercent(selfLoad.cpuPercent)) / \(MetricFormatters.bytes(selfLoad.memoryBytes))"
                )
                .font(.system(size: 10))
                .foregroundStyle(.white.opacity(0.65))
            }

            Button(action: onQuit) {
                Image(systemName: "power")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.7))
                    .padding(4)
            }
            .buttonStyle(.plain)
            .help("Quit Notch Monitor")
        }
    }

    private func alertBanner(_ alert: AlertEvent) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 10.5))
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 1) {
                Text(alert.title)
                    .font(.system(size: 10, weight: .semibold))
                Text(alert.message)
                    .font(.system(size: 9.5))
                    .foregroundStyle(.white.opacity(0.8))
                    .lineLimit(2)
            }
            Spacer(minLength: 4)
            Button {
                renderer.clearAlert()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.65))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.orange.opacity(0.16))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(Color.orange.opacity(0.45), lineWidth: 0.75)
                )
        )
    }

    private func resourcesSection(_ resources: ResourceMetrics) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            metricBarRow(
                label: "CPU",
                valueText: MetricFormatters.wholePercent(resources.cpuTotal),
                ratio: resources.cpuTotal / 100.0,
                tint: resources.cpuTotal >= 90 ? .red : .cyan,
                detail: "User \(MetricFormatters.wholePercent(resources.cpuUser)) / Sys \(MetricFormatters.wholePercent(resources.cpuSystem))"
            )

            HStack(spacing: 8) {
                Text("Cores:")
                    .foregroundStyle(.white.opacity(0.65))
                coreGroup(label: "P", cores: Array(resources.performanceCores))
                coreGroup(label: "E", cores: Array(resources.efficiencyCores))
                Spacer()
                Text("Temp: \(MetricFormatters.celsius(resources.temperatureMax))")
                    .foregroundStyle(
                        (resources.temperatureMax ?? 0) >= 95 ? .red : .white.opacity(0.9)
                    )
            }
            .font(.system(size: 10.5))

            metricBarRow(
                label: "GPU",
                valueText: MetricFormatters.wholePercent(resources.gpuUsage),
                ratio: (resources.gpuUsage ?? 0.0) / 100.0,
                tint: .mint,
                detail: resources.gpuUsage == nil ? "Unavailable" : ""
            )

            metricBarRow(
                label: "MEM",
                valueText: MetricFormatters.wholePercent(resources.memoryUsedPercent),
                ratio: resources.memoryUsedRatio,
                tint: resources.memoryPressure == .critical ? .red : .blue,
                detail: "\(resources.memoryPressure.rawValue) / Swap \(MetricFormatters.bytes(resources.swapUsedBytes))"
            )

            HStack(spacing: 6) {
                Text("Disk")
                    .foregroundStyle(.white.opacity(0.65))
                    .frame(width: 34, alignment: .leading)
                Text("R: \(MetricFormatters.throughput(resources.diskReadBps))")
                Text("W: \(MetricFormatters.throughput(resources.diskWriteBps))")
                Spacer()
                if let storage = MetricFormatters.storageSummary(
                    usedBytes: resources.diskUsedBytes,
                    totalBytes: resources.diskTotalBytes
                ) {
                    Text(storage)
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.72))
                }
            }

            HStack(spacing: 6) {
                Text("Net")
                    .foregroundStyle(.white.opacity(0.65))
                    .frame(width: 34, alignment: .leading)
                Text("↓ \(MetricFormatters.throughput(resources.netInBps))")
                Text("↑ \(MetricFormatters.throughput(resources.netOutBps))")
                Spacer()
                if let iface = resources.networkInterface {
                    Text(iface)
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.65))
                }
            }

            HStack(spacing: 6) {
                Text("Batt")
                    .foregroundStyle(.white.opacity(0.65))
                    .frame(width: 34, alignment: .leading)
                Text(MetricFormatters.wholePercent(resources.batteryPercent))
                Text(resources.isCharging ? "(Charging / AC)" : "(Discharging)")
                    .foregroundStyle(.white.opacity(0.7))
                Spacer()
                if let uptime = resources.uptimeSeconds {
                    Text("Up: \(MetricFormatters.uptime(uptime))")
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.72))
                }
            }
        }
    }

    private func metricBarRow(
        label: String,
        valueText: String,
        ratio: Double,
        tint: Color,
        detail: String
    ) -> some View {
        let clamped = ratio.isFinite ? min(max(ratio, 0.0), 1.0) : 0.0
        return HStack(spacing: 6) {
            Text(label)
                .foregroundStyle(.white.opacity(0.65))
                .frame(width: 32, alignment: .leading)
            Text(valueText)
                .frame(width: 34, alignment: .trailing)
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color.white.opacity(0.12))
                    RoundedRectangle(cornerRadius: 3)
                        .fill(tint)
                        .frame(width: proxy.size.width * clamped)
                }
            }
            .frame(height: 7)
            Text(detail)
                .font(.system(size: 10))
                .foregroundStyle(.white.opacity(0.72))
                .lineLimit(1)
                .frame(width: 136, alignment: .trailing)
        }
    }

    private func coreGroup(label: String, cores: [Double]) -> some View {
        HStack(spacing: 2) {
            Text(label)
                .foregroundStyle(.white.opacity(0.65))
            HStack(spacing: 2) {
                ForEach(Array(cores.enumerated()), id: \.offset) { _, load in
                    let normalized = load.isFinite ? min(max(load / 100.0, 0.0), 1.0) : 0.0
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(
                            normalized > 0.75
                                ? Color.orange
                                : Color.cyan.opacity(0.2 + normalized * 0.8)
                        )
                        .frame(width: 8, height: 8)
                }
            }
        }
    }

    private func historySection(_ history: [SystemSnapshot]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("History (60s)")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.78))
                Spacer()
                Text("\(history.count) / 60s")
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.55))
            }

            HStack(spacing: 10) {
                sparklineCard(
                    title: "CPU",
                    values: history.map { $0.resources.cpuTotal / 100.0 },
                    color: .cyan
                )
                sparklineCard(
                    title: "MEM",
                    values: history.map { $0.resources.memoryUsedRatio },
                    color: .blue
                )
            }
        }
    }

    private func sparklineCard(title: String, values: [Double], color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 9.5, weight: .medium))
                .foregroundStyle(.white.opacity(0.65))
            SparklineView(values: values, strokeColor: color)
                .frame(height: 28)
        }
        .padding(6)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(Color.white.opacity(0.06))
        )
    }

    private func processesSection(topCpu: [ProcessEntry], topMem: [ProcessEntry]) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("Top Processes (CPU / MEM)")
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(.white.opacity(0.78))

            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(Array(topCpu.enumerated()), id: \.element.id) { index, process in
                        HStack(spacing: 4) {
                            Text("\(index + 1). \(process.name)")
                                .lineLimit(1)
                                .truncationMode(.tail)
                            Spacer(minLength: 4)
                            Text(MetricFormatters.oneDecimalPercent(process.cpuPercent))
                                .foregroundStyle(.white.opacity(0.8))
                        }
                    }
                }
                .frame(maxWidth: .infinity)

                Rectangle()
                    .fill(Color.white.opacity(0.12))
                    .frame(width: 1)

                VStack(alignment: .leading, spacing: 3) {
                    ForEach(Array(topMem.enumerated()), id: \.element.id) { index, process in
                        HStack(spacing: 4) {
                            Text("\(index + 1). \(process.name)")
                                .lineLimit(1)
                                .truncationMode(.tail)
                            Spacer(minLength: 4)
                            Text(MetricFormatters.bytes(process.memoryBytes))
                                .foregroundStyle(.white.opacity(0.8))
                        }
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .font(.system(size: 10))
        }
    }

    private func sensorsSection(_ sensors: SensorMetrics) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Sensors")
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(.white.opacity(0.78))

            HStack {
                Text("Accel: \(MetricFormatters.vector3(sensors.accelerometer))")
                Spacer()
                Text("Gyro: \(MetricFormatters.vector3(sensors.gyroscope))")
            }
            .font(.system(size: 10))

            HStack {
                let brightnessSuffix = sensors.screenBrightness.map {
                    " (Disp \(MetricFormatters.wholePercent($0 * 100.0)))"
                } ?? ""
                Text("Light: \(MetricFormatters.lux(sensors.ambientLightLux))\(brightnessSuffix)")
                Spacer()
                HStack(spacing: 5) {
                    HingeAngleGraphicView(degrees: sensors.hingeAngleDeg)
                        .frame(width: 24, height: 14)
                    Text("Hinge: \(MetricFormatters.degrees(sensors.hingeAngleDeg))")
                }
            }
            .font(.system(size: 10))
        }
    }
}

/// Compact side-profile MacBook lid graphic reacting to the live hinge opening angle (F-2.3).
private struct HingeAngleGraphicView: View {
    let degrees: Double?

    var body: some View {
        Canvas { context, size in
            let hinge = CGPoint(x: size.width * 0.44, y: size.height - 2.5)
            let baseLength = size.width * 0.46
            let lidLength = size.height * 0.82

            var basePath = Path()
            basePath.move(to: hinge)
            basePath.addLine(to: CGPoint(x: hinge.x + baseLength, y: hinge.y))
            context.stroke(basePath, with: .color(.white.opacity(0.65)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))

            if let degrees, degrees.isFinite {
                let clamped = min(max(degrees, 0.0), 180.0)
                let radians = clamped * .pi / 180.0
                let lidEnd = CGPoint(
                    x: hinge.x + cos(radians) * lidLength,
                    y: hinge.y - sin(radians) * lidLength
                )
                var lidPath = Path()
                lidPath.move(to: hinge)
                lidPath.addLine(to: lidEnd)
                context.stroke(lidPath, with: .color(.cyan), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))

                // Subtle opening arc
                var arcPath = Path()
                arcPath.addArc(
                    center: hinge,
                    radius: 5.5,
                    startAngle: .degrees(0),
                    endAngle: .degrees(-clamped),
                    clockwise: true
                )
                context.stroke(arcPath, with: .color(.cyan.opacity(0.45)), lineWidth: 1.0)
            }

            let jointDot = Path(ellipseIn: CGRect(x: hinge.x - 1.5, y: hinge.y - 1.5, width: 3, height: 3))
            context.fill(jointDot, with: .color(.white.opacity(0.9)))
        }
    }
}

private struct SparklineView: View {
    let values: [Double]
    let strokeColor: Color

    var body: some View {
        Canvas { context, size in
            guard values.count >= 2 else {
                if let single = values.first, single.isFinite {
                    let clamped = min(max(single, 0.0), 1.0)
                    let y = size.height * (1.0 - clamped)
                    let dot = Path(ellipseIn: CGRect(x: size.width - 3, y: y - 1.5, width: 3, height: 3))
                    context.fill(dot, with: .color(strokeColor))
                }
                return
            }

            let stepX = size.width / CGFloat(max(values.count - 1, 1))
            var linePath = Path()
            for (index, rawValue) in values.enumerated() {
                let clamped = rawValue.isFinite ? min(max(rawValue, 0.0), 1.0) : 0.0
                let point = CGPoint(
                    x: CGFloat(index) * stepX,
                    y: size.height * (1.0 - clamped)
                )
                if index == 0 {
                    linePath.move(to: point)
                } else {
                    linePath.addLine(to: point)
                }
            }

            var fillPath = linePath
            fillPath.addLine(to: CGPoint(x: size.width, y: size.height))
            fillPath.addLine(to: CGPoint(x: 0, y: size.height))
            fillPath.closeSubpath()

            context.fill(fillPath, with: .color(strokeColor.opacity(0.18)))
            context.stroke(linePath, with: .color(strokeColor), lineWidth: 1.5)
        }
    }
}
