# NotchMonitor (M2 MacBook Air Dedicated Hardware Monitor)

M2 MacBook Air（Apple Silicon / ノッチ搭載機・macOS 14+ / Swift 6.0）単体前提の軽量・Read-Only・ローカル完結型ノッチ常駐モニターアプリです。  
仕様の詳細は [`macos_r_f_l.md`](macos_r_f_l.md)、開発ガイドラインは [`AGENTS.md`](AGENTS.md) を参照してください。

## 設計原則
- **完全 Read-Only（F-6.1）**: OS・ハードウェアへの書き込みや制御処理を持ちません。加速度・ジャイロも設定書き換えを伴う有効化処理は行わず、受動的に取得可能な値のみ表示します（未配信時は `N/A`）。
- **外部通信ゼロ（F-8.1）**: 外部依存パッケージ・ネットワーク通信・テレメトリを一切持ちません。
- **描画分離（F-5.1）**: UI ターゲット（`NotchMonitorUI`）は OS API や Collector を参照せず、`MonitorRenderer` / `SystemSnapshot` 経由で渡されたデータのみを描画します。
- **単体前提（R-9 対象外）**: マルチディスプレイ対応や DB 永続化（F-4.2）は初期スコープに含めません。

## 構成

```text
Package.swift
Sources/
  Core/                              # NotchMonitorCore (Foundationのみ)
    Models/                          # SystemSnapshot, ResourceMetrics, ProcessEntry, SensorMetrics, SelfMetrics
    Buffer/SnapshotBuffer.swift      # 直近60件のリングバッファ (F-4.1)
    Alert/AlertEvaluator.swift       # しきい値・10秒連続・300秒クールダウン判定 (F-1.5)
    Rendering/MonitorRenderer.swift  # UI分離インターフェース (F-5.1)
    Dummy/DummySnapshotGenerator.swift
  Collectors/                        # NotchMonitorCollectors (完全 Read-Only)
    CPUMetricsCollector.swift        # host_processor_info (P/Eコア別・User/Sys内訳)
    MemoryMetricsCollector.swift     # host_statistics64 + vm.swapusage + memory pressure
    GPUMetricsCollector.swift        # IOKit IOAccelerator PerformanceStatistics
    DiskMetricsCollector.swift       # IOKit IOBlockStorageDriver
    NetworkMetricsCollector.swift    # getifaddrs (ローカルカウンタ読み取りのみ)
    BatteryMetricsCollector.swift    # IOPowerSources
    IOHIDEventBridge.swift           # Read-Only IOHIDEventSystemClient 動的ブリッジ
    TemperatureMetricsCollector.swift# IOHIDEventSystemClient (0xFF00 / 0x0005)
    SensorMetricsCollector.swift     # 環境光 / 画面輝度 / ヒンジ角度 / 受動Accel・Gyro
    ProcessMetricsCollector.swift    # libproc (CPU上位5件・メモリ上位5件)
    SelfMetricsCollector.swift       # task_info (自アプリ負荷 F-7.5)
    SystemSnapshotCollector.swift    # 統合スナップショット収集 (F-1.1)
  UI/                                # NotchMonitorUI (SwiftUI + NotchMonitorCoreのみ)
    MonitorRenderers.swift
    NotchCompactView.swift           # 左: CPU%/温度, 右: MEM%/バッテリー% (F-3.1)
    PinnedPanelView.swift            # ノッチ直下のピン留め詳細パネル (F-3.5)
  App/                               # NotchMonitor (AppKit NSPanel + AppDelegate)
    NotchLayout.swift
    LocalAlertNotifier.swift
    AppDelegate.swift
    main.swift
Tests/
  CoreTests/
    SnapshotBufferTests.swift
    AlertEvaluatorTests.swift
    CollectorParsingTests.swift
scripts/
  build-app.sh                       # Release ビルド・Info.plist生成・アドホック署名 (.app)
```

## ビルド・テスト・起動

リポジトリルートから以下を実行します（外部パッケージ不要・オフライン実行可能）。

### Unit Test の実行
```sh
swift test
```

### ビルド
```sh
swift build
```

### アプリの `.app` バンドル生成と起動（推奨：ローカル通知 F-1.5 対応）
macOS 通知センター（`UserNotifications`）を有効にするには、`.app` バンドルとしてビルドして起動します。

```sh
./scripts/build-app.sh
open dist/NotchMonitor.app
```

開発中の簡易起動（CLI 実行・通知は無効化）やダミーデータモードでの確認も可能です。
```sh
swift run NotchMonitor
swift run NotchMonitor -- --dummy
```

- 起動するとノッチの左右にコンパクト表示（左: `CPU % | °C`、右: `MEM % | バッテリー %`）が表示されます。
- 左右いずれかのエリアをクリックすると、ノッチ直下のピン留め詳細パネルが開閉します。
- コンパクト表示の右クリックメニューから「テスト通知を送信」でローカル通知（F-1.5）の動作確認ができます。
- 詳細パネル左上の「固定解除」でパネルを閉じ、右上の電源アイコンまたはコンパクト表示の右クリックメニューからアプリを終了できます。
