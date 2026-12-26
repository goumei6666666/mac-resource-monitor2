import SwiftUI
import NotchMonitorCore

/// Apple Native Glass 3-tab pinned detail panel displayed beneath the notch (F-3.3, F-3.4, F-3.5, F-2.5).
/// Tabs: `概要` (Overview), `詳細・センサー` (Details & Sensors), `設定` (Settings).
/// Strictly consumes `PinnedPanelRenderer` with zero OS API access (F-5.1).
public struct PinnedPanelView: View {
    public static let preferredWidth: CGFloat = 382

    @ObservedObject private var renderer: PinnedPanelRenderer
    private let onUnpin: () -> Void
    private let onSelectTab: (DetailPanelTab) -> Void
    private let onUpdateSettings: (MonitorSettings) -> Void
    private let onRedetectSensors: () -> Void
    private let onOpenLoginItemsSettings: (() -> Void)?
    private let onQuit: () -> Void

    public init(
        renderer: PinnedPanelRenderer,
        onUnpin: @escaping () -> Void,
        onSelectTab: @escaping (DetailPanelTab) -> Void = { _ in },
        onUpdateSettings: @escaping (MonitorSettings) -> Void = { _ in },
        onRedetectSensors: @escaping () -> Void = {},
        onOpenLoginItemsSettings: (() -> Void)? = nil,
        onQuit: @escaping () -> Void
    ) {
        self.renderer = renderer
        self.onUnpin = onUnpin
        self.onSelectTab = onSelectTab
        self.onUpdateSettings = onUpdateSettings
        self.onRedetectSensors = onRedetectSensors
        self.onOpenLoginItemsSettings = onOpenLoginItemsSettings
        self.onQuit = onQuit
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            headerSection

            if let alert = renderer.latestAlert {
                alertBanner(alert)
            }

            if let notice = renderer.statusNotice {
                statusNoticeBanner(notice)
            }

            segmentedTabBar

            Group {
                switch renderer.activeTab {
                case .overview:
                    overviewTabContent
                case .detailsAndSensors:
                    detailsAndSensorsTabContent
                case .settings:
                    settingsTabContent
                }
            }
        }
        .padding(14)
        .frame(width: Self.preferredWidth)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Color(red: 0.09, green: 0.10, blue: 0.13).opacity(0.76))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.17), lineWidth: 1)
                )
        )
        .foregroundStyle(.white)
        .font(.system(size: 11.5, design: .rounded))
        .monospacedDigit()
        .environment(\.colorScheme, .dark)
    }

    // MARK: - Header & Segmented Tabs

    private var headerSection: some View {
        HStack(spacing: 8) {
            Button(action: onUnpin) {
                Label("固定解除", systemImage: "pin.slash.fill")
                    .font(.system(size: 10.5, weight: .semibold))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4.5)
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
                    .foregroundStyle(.white.opacity(0.75))
                    .padding(5)
                    .background(Circle().fill(Color.white.opacity(0.10)))
            }
            .buttonStyle(.plain)
            .help("Notch Monitor を終了")
        }
    }

    private var segmentedTabBar: some View {
        HStack(spacing: 3) {
            ForEach(DetailPanelTab.allCases, id: \.self) { tab in
                let isSelected = renderer.activeTab == tab
                Button {
                    onSelectTab(tab)
                } label: {
                    Text(tab.displayName)
                        .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? .white : .white.opacity(0.65))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5.5)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(isSelected ? Color.white.opacity(0.18) : Color.clear)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.white.opacity(0.08))
        )
    }

    private func alertBanner(_ alert: AlertEvent) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 10.5))
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 1) {
                Text(alert.title)
                    .font(.system(size: 10.5, weight: .semibold))
                Text(alert.message)
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.82))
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
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.orange.opacity(0.16))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(Color.orange.opacity(0.45), lineWidth: 0.75)
                )
        )
    }

    private func statusNoticeBanner(_ notice: StatusNotice) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Image(systemName: "info.circle.fill")
                .font(.system(size: 10.5))
                .foregroundStyle(.cyan)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 3) {
                Text(notice.title)
                    .font(.system(size: 10.5, weight: .semibold))
                Text(notice.message)
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.84))
                if notice.showsLoginItemsShortcut, let onOpenLoginItemsSettings {
                    Button("システム設定のログイン項目を開く") {
                        onOpenLoginItemsSettings()
                    }
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.cyan)
                    .buttonStyle(.plain)
                    .padding(.top, 1)
                }
            }
            Spacer(minLength: 4)
            Button {
                renderer.clearNotice()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.65))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.cyan.opacity(0.14))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(Color.cyan.opacity(0.42), lineWidth: 0.75)
                )
        )
    }

    // MARK: - Tab 1: Overview

    @ViewBuilder
    private var overviewTabContent: some View {
        if let snapshot = renderer.latestSnapshot {
            let resources = snapshot.resources
            let settings = renderer.settings

            VStack(alignment: .leading, spacing: 9) {
                // CPU Card
                glassSubCard {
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
                                .foregroundStyle(.white.opacity(0.62))
                            coreGroup(label: "P", cores: Array(resources.performanceCores))
                            coreGroup(label: "E", cores: Array(resources.efficiencyCores))
                            Spacer()
                            Text("Temp: \(MetricFormatters.celsius(resources.temperatureMax))")
                                .foregroundStyle(
                                    (resources.temperatureMax ?? 0) >= 95 ? .red : .white.opacity(0.92)
                                )
                        }
                        .font(.system(size: 10.5))
                    }
                }

                // Memory, GPU & Battery Card
                glassSubCard {
                    VStack(alignment: .leading, spacing: 6) {
                        metricBarRow(
                            label: "MEM",
                            valueText: MetricFormatters.wholePercent(resources.memoryUsedPercent),
                            ratio: resources.memoryUsedRatio,
                            tint: resources.memoryPressure == .critical ? .red : Color(red: 0.38, green: 0.65, blue: 1.0),
                            detail: "\(resources.memoryPressure.rawValue) / Swap \(MetricFormatters.bytes(resources.swapUsedBytes))"
                        )

                        if settings.isModuleEnabled(.gpu) {
                            metricBarRow(
                                label: "GPU",
                                valueText: MetricFormatters.wholePercent(resources.gpuUsage),
                                ratio: (resources.gpuUsage ?? 0.0) / 100.0,
                                tint: .mint,
                                detail: resources.gpuUsage == nil ? "Unavailable" : ""
                            )
                        }

                        HStack(spacing: 6) {
                            Text("Batt")
                                .foregroundStyle(.white.opacity(0.62))
                                .frame(width: 32, alignment: .leading)
                            Text(MetricFormatters.wholePercent(resources.batteryPercent))
                            Text(resources.isCharging ? "(Charging / AC)" : "(Discharging)")
                                .foregroundStyle(.white.opacity(0.68))
                            Spacer()
                            if let uptime = resources.uptimeSeconds {
                                Text("Up: \(MetricFormatters.uptime(uptime))")
                                    .font(.system(size: 10))
                                    .foregroundStyle(.white.opacity(0.68))
                            }
                        }
                        .font(.system(size: 10.5))
                    }
                }

                // Disk & Network Card (if enabled)
                if settings.isModuleEnabled(.disk) || settings.isModuleEnabled(.network) {
                    glassSubCard {
                        VStack(alignment: .leading, spacing: 5) {
                            if settings.isModuleEnabled(.disk) {
                                HStack(spacing: 6) {
                                    Text("Disk")
                                        .foregroundStyle(.white.opacity(0.62))
                                        .frame(width: 32, alignment: .leading)
                                    Text("R: \(MetricFormatters.throughput(resources.diskReadBps))")
                                    Text("W: \(MetricFormatters.throughput(resources.diskWriteBps))")
                                    Spacer()
                                    if let storage = MetricFormatters.storageSummary(
                                        usedBytes: resources.diskUsedBytes,
                                        totalBytes: resources.diskTotalBytes
                                    ) {
                                        Text(storage)
                                            .font(.system(size: 10))
                                            .foregroundStyle(.white.opacity(0.68))
                                    }
                                }
                            }
                            if settings.isModuleEnabled(.network) {
                                HStack(spacing: 6) {
                                    Text("Net")
                                        .foregroundStyle(.white.opacity(0.62))
                                        .frame(width: 32, alignment: .leading)
                                    Text("↓ \(MetricFormatters.throughput(resources.netInBps))")
                                    Text("↑ \(MetricFormatters.throughput(resources.netOutBps))")
                                    Spacer()
                                    if let iface = resources.networkInterface {
                                        Text(iface)
                                            .font(.system(size: 10))
                                            .foregroundStyle(.white.opacity(0.65))
                                    }
                                }
                            }
                        }
                        .font(.system(size: 10.5))
                    }
                }

                // 60-sample History Card
                if settings.isModuleEnabled(.history) {
                    glassSubCard {
                        historySection(renderer.history)
                    }
                }
            }
        } else {
            waitingPlaceholder
        }
    }

    // MARK: - Tab 2: Details & Sensors

    @ViewBuilder
    private var detailsAndSensorsTabContent: some View {
        if let snapshot = renderer.latestSnapshot {
            let settings = renderer.settings
            VStack(alignment: .leading, spacing: 9) {
                if settings.isModuleEnabled(.processes) {
                    glassSubCard {
                        processesSection(
                            topCpu: Array(snapshot.topCpuProcesses.prefix(5)),
                            topMem: Array(snapshot.topMemProcesses.prefix(5))
                        )
                    }
                }

                if settings.isModuleEnabled(.sensors) {
                    glassSubCard {
                        sensorsSection(snapshot.sensors, availability: settings.sensorAvailability)
                    }
                }

                if !settings.isModuleEnabled(.processes) && !settings.isModuleEnabled(.sensors) {
                    glassSubCard {
                        Text("「プロセス」と「センサー」が設定タブで OFF になっています。")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.white.opacity(0.65))
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.vertical, 12)
                    }
                }
            }
        } else {
            waitingPlaceholder
        }
    }

    // MARK: - Tab 3: Settings

    private var settingsTabContent: some View {
        let settings = renderer.settings
        return VStack(alignment: .leading, spacing: 9) {
            // Polling Interval (F-7.1 / F-7.4)
            glassSubCard {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("更新間隔")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.85))
                        Spacer()
                        if renderer.isLowPowerModeActive {
                            Text("低電力モード中: 10秒自動")
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundStyle(.orange)
                        } else {
                            Text("低電力時は自動10秒")
                                .font(.system(size: 9.5))
                                .foregroundStyle(.white.opacity(0.55))
                        }
                    }

                    HStack(spacing: 5) {
                        ForEach(PollingInterval.allCases, id: \.self) { interval in
                            let selected = settings.pollingInterval == interval
                            Button {
                                var updated = settings
                                updated.pollingInterval = interval
                                onUpdateSettings(updated)
                            } label: {
                                Text(interval.displayName)
                                    .font(.system(size: 10, weight: selected ? .semibold : .medium))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 5)
                                    .background(
                                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                                            .fill(selected ? Color.cyan.opacity(0.28) : Color.white.opacity(0.07))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                                    .strokeBorder(selected ? Color.cyan.opacity(0.6) : Color.clear, lineWidth: 0.8)
                                            )
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            // Idle Mode & Expand Animation (F-3.2)
            glassSubCard {
                VStack(alignment: .leading, spacing: 7) {
                    Text("ノッチ待機表示（F-3.2）")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.85))

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 5) {
                        ForEach(IdleAppearance.allCases, id: \.self) { mode in
                            let selected = settings.idleAppearance == mode
                            Button {
                                var updated = settings
                                updated.idleAppearance = mode
                                onUpdateSettings(updated)
                            } label: {
                                Text(mode.displayName)
                                    .font(.system(size: 10, weight: selected ? .semibold : .medium))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 5)
                                    .background(
                                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                                            .fill(selected ? Color.cyan.opacity(0.28) : Color.white.opacity(0.07))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                                    .strokeBorder(selected ? Color.cyan.opacity(0.6) : Color.clear, lineWidth: 0.8)
                                            )
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    HStack(spacing: 6) {
                        Text("展開アニメ")
                            .font(.system(size: 10))
                            .foregroundStyle(.white.opacity(0.72))
                        Spacer()
                        ForEach(ExpandAnimationStyle.allCases, id: \.self) { style in
                            let selected = settings.expandAnimation == style
                            Button {
                                var updated = settings
                                updated.expandAnimation = style
                                onUpdateSettings(updated)
                            } label: {
                                Text(style.displayName)
                                    .font(.system(size: 9.5, weight: selected ? .semibold : .medium))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(
                                        Capsule()
                                            .fill(selected ? Color.cyan.opacity(0.28) : Color.white.opacity(0.07))
                                            .overlay(
                                                Capsule()
                                                    .strokeBorder(selected ? Color.cyan.opacity(0.6) : Color.clear, lineWidth: 0.8)
                                            )
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.top, 2)
                }
            }

            // Compact 4-slot customization (F-3.4)
            glassSubCard {
                VStack(alignment: .leading, spacing: 6) {
                    Text("ノッチ左右 4 枠の項目（F-3.4）")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.85))

                    HStack(spacing: 8) {
                        wingSlotPicker(
                            title: "左1",
                            selection: settings.compactLeftMetrics[0]
                        ) { newValue in
                            var updated = settings
                            updated.compactLeftMetrics[0] = newValue
                            onUpdateSettings(updated)
                        }
                        wingSlotPicker(
                            title: "左2",
                            selection: settings.compactLeftMetrics[1]
                        ) { newValue in
                            var updated = settings
                            updated.compactLeftMetrics[1] = newValue
                            onUpdateSettings(updated)
                        }
                    }

                    HStack(spacing: 8) {
                        wingSlotPicker(
                            title: "右1",
                            selection: settings.compactRightMetrics[0]
                        ) { newValue in
                            var updated = settings
                            updated.compactRightMetrics[0] = newValue
                            onUpdateSettings(updated)
                        }
                        wingSlotPicker(
                            title: "右2",
                            selection: settings.compactRightMetrics[1]
                        ) { newValue in
                            var updated = settings
                            updated.compactRightMetrics[1] = newValue
                            onUpdateSettings(updated)
                        }
                    }
                }
            }

            // Optional Modules ON/OFF + Sensor Re-detect (F-3.4 / F-7.2 / F-2.5)
            glassSubCard {
                VStack(alignment: .leading, spacing: 7) {
                    HStack {
                        Text("表示・収集ブロック ON/OFF")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.85))
                        Spacer()
                        Button("センサー再検出") {
                            onRedetectSensors()
                        }
                        .font(.system(size: 9.5, weight: .semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3.5)
                        .background(Capsule().fill(Color.white.opacity(0.12)))
                        .buttonStyle(.plain)
                    }

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 5) {
                        ForEach(OptionalMonitorModule.allCases, id: \.self) { module in
                            let enabled = settings.isModuleEnabled(module)
                            Button {
                                var updated = settings
                                if enabled {
                                    updated.enabledModules.remove(module)
                                } else {
                                    updated.enabledModules.insert(module)
                                }
                                onUpdateSettings(updated)
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: enabled ? "checkmark.circle.fill" : "circle")
                                        .font(.system(size: 10))
                                        .foregroundStyle(enabled ? .cyan : .white.opacity(0.4))
                                    Text(module.displayName)
                                        .font(.system(size: 10, weight: enabled ? .semibold : .regular))
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 4.5)
                                .background(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .fill(enabled ? Color.cyan.opacity(0.18) : Color.white.opacity(0.05))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                                .strokeBorder(enabled ? Color.cyan.opacity(0.45) : Color.white.opacity(0.08), lineWidth: 0.75)
                                        )
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private func wingSlotPicker(
        title: String,
        selection: CompactMetricKind,
        onSelect: @escaping (CompactMetricKind) -> Void
    ) -> some View {
        HStack(spacing: 4) {
            Text(title)
                .font(.system(size: 10))
                .foregroundStyle(.white.opacity(0.6))
                .frame(width: 22, alignment: .leading)
            Menu {
                ForEach(CompactMetricKind.allCases, id: \.self) { kind in
                    Button {
                        onSelect(kind)
                    } label: {
                        if kind == selection {
                            Label(kind.displayName, systemImage: "checkmark")
                        } else {
                            Text(kind.displayName)
                        }
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    Text(selection.displayName)
                        .font(.system(size: 10, weight: .medium))
                        .lineLimit(1)
                    Spacer(minLength: 2)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 8.5))
                        .foregroundStyle(.white.opacity(0.55))
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color.white.opacity(0.08))
                )
            }
            .menuStyle(.borderlessButton)
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: - Shared Subviews

    private var waitingPlaceholder: some View {
        Text("スナップショットを取得中...")
            .font(.system(size: 11.5))
            .foregroundStyle(.white.opacity(0.65))
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.vertical, 24)
    }

    private func glassSubCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.white.opacity(0.06))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.08), lineWidth: 0.75)
                    )
            )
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
                .foregroundStyle(.white.opacity(0.62))
                .frame(width: 32, alignment: .leading)
            Text(valueText)
                .fontWeight(.semibold)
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
            .frame(height: 6.5)
            Text(detail)
                .font(.system(size: 10))
                .foregroundStyle(.white.opacity(0.72))
                .lineLimit(1)
                .frame(width: 132, alignment: .trailing)
        }
    }

    private func coreGroup(label: String, cores: [Double]) -> some View {
        HStack(spacing: 2) {
            Text(label)
                .foregroundStyle(.white.opacity(0.62))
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
                Text("推移グラフ (\(renderer.effectivePollingInterval.historyWindowLabel()))")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.82))
                Spacer()
                Text("\(history.count) / 60")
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
                    color: Color(red: 0.38, green: 0.65, blue: 1.0)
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
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.white.opacity(0.05))
        )
    }

    private func processesSection(topCpu: [ProcessEntry], topMem: [ProcessEntry]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("上位プロセス (CPU / MEM)")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.85))
                Spacer()
                Text("このタブ表示中のみ取得")
                    .font(.system(size: 9.5))
                    .foregroundStyle(.white.opacity(0.52))
            }

            if topCpu.isEmpty && topMem.isEmpty {
                Text("プロセス情報を取得中...")
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.6))
                    .padding(.vertical, 6)
            } else {
                HStack(alignment: .top, spacing: 10) {
                    VStack(alignment: .leading, spacing: 3.5) {
                        ForEach(Array(topCpu.enumerated()), id: \.element.id) { index, process in
                            HStack(spacing: 4) {
                                Text("\(index + 1). \(process.name)")
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                                Spacer(minLength: 4)
                                Text(MetricFormatters.oneDecimalPercent(process.cpuPercent))
                                    .foregroundStyle(.cyan.opacity(0.9))
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)

                    Rectangle()
                        .fill(Color.white.opacity(0.12))
                        .frame(width: 1)

                    VStack(alignment: .leading, spacing: 3.5) {
                        ForEach(Array(topMem.enumerated()), id: \.element.id) { index, process in
                            HStack(spacing: 4) {
                                Text("\(index + 1). \(process.name)")
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                                Spacer(minLength: 4)
                                Text(MetricFormatters.bytes(process.memoryBytes))
                                    .foregroundStyle(.white.opacity(0.82))
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
                .font(.system(size: 10))
            }
        }
    }

    private func sensorsSection(_ sensors: SensorMetrics, availability: SensorAvailability?) -> some View {
        let showLight = (availability?.ambientLight ?? true) || (availability?.screenBrightness ?? true)
        let showHinge = availability?.hingeAngle ?? true
        let showAccel = availability?.accelerometer ?? false
        let showGyro = availability?.gyroscope ?? false
        let hasAnyVisible = showLight || showHinge || showAccel || showGyro

        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("物理・環境センサー")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.85))
                Spacer()
                if let availability {
                    Text("測定可能 \(availability.availableCount) 項目")
                        .font(.system(size: 9.5))
                        .foregroundStyle(.mint.opacity(0.9))
                }
            }

            if !hasAnyVisible {
                HStack {
                    Text("測定可能なセンサーが検出されていません。")
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.62))
                    Spacer()
                    Button("再検出") {
                        onRedetectSensors()
                    }
                    .font(.system(size: 9.5, weight: .semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Color.white.opacity(0.12)))
                    .buttonStyle(.plain)
                }
            } else {
                if showLight || showHinge {
                    HStack(spacing: 8) {
                        if showLight {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("環境光 / 輝度")
                                    .font(.system(size: 9.5))
                                    .foregroundStyle(.white.opacity(0.58))
                                HStack(spacing: 4) {
                                    if availability?.ambientLight ?? true {
                                        Text(MetricFormatters.lux(sensors.ambientLightLux))
                                            .font(.system(size: 11, weight: .semibold))
                                    }
                                    if (availability?.screenBrightness ?? true), let brightness = sensors.screenBrightness {
                                        Text("Disp \(MetricFormatters.wholePercent(brightness * 100.0))")
                                            .font(.system(size: 10))
                                            .foregroundStyle(.white.opacity(0.75))
                                    }
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(8)
                            .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.05)))
                        }

                        if showHinge {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("ヒンジ角度")
                                    .font(.system(size: 9.5))
                                    .foregroundStyle(.white.opacity(0.58))
                                HStack(spacing: 6) {
                                    HingeAngleGraphicView(degrees: sensors.hingeAngleDeg)
                                        .frame(width: 26, height: 15)
                                    Text(MetricFormatters.degrees(sensors.hingeAngleDeg))
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundStyle(.cyan)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(8)
                            .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.05)))
                        }
                    }
                }

                if showAccel || showGyro {
                    HStack {
                        if showAccel {
                            Text("Accel: \(MetricFormatters.vector3(sensors.accelerometer))")
                        }
                        Spacer()
                        if showGyro {
                            Text("Gyro: \(MetricFormatters.vector3(sensors.gyroscope))")
                        }
                    }
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.82))
                }
            }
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
