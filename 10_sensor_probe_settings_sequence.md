# 初回センサー検出・設定永続化シーケンス（`F-2.5` / `F-8.2`）

- **対応 R / F**：`R-2, R-6, R-8` / `F-2.5, F-6.1, F-8.2`
- **テーマ**：初回起動時の受動センサー診断・`settings.json` 保存・2回目以降の収集スキップおよびUI非表示の流れ
- **図法の選定理由**：起動時の初回プローブ有無による分岐と、`NotchMonitorUI` へ「測定可能なセンサー項目のみ」を渡す境界を時系列で示すため、`sequenceDiagram` を選定。
- **粒度**：App / 設定ストア / 収集層 / macOS / UI の主要コンポーネント単位

```mermaid
sequenceDiagram
    autonumber
    participant Delegate as AppDelegate (起動制御)
    participant Store as SettingsStore (settings.json)
    participant Collector as SensorMetricsCollector (Read-Only)
    participant OS as macOS HID / DisplayServices
    participant UI as PinnedPanelRenderer (UI表示層)

    Delegate->>Store: 設定読込要求 (settings.json)
    Store-->>Delegate: MonitorSettings (sensorAvailability 有無)

    opt 初回起動時 (sensorAvailability 未保存) または手動再検出時
        Delegate->>Collector: 初回受動プローブ要求 (Read-Only)
        Collector->>OS: 各センサー1回試し読み (ALS/輝度/ヒンジ/受動Accel・Gyro)
        OS-->>Collector: 取得結果 (値あり / 未配信)
        Collector-->>Delegate: 測定可否マップ (SensorAvailability)
        Delegate->>Store: 測定可否マップを原子保存 (settings.json)
    end

    Delegate->>Collector: 収集対象設定 (測定可能センサーのみ有効化)
    Delegate->>UI: 表示対象センサー設定 (測定不可センサーを非表示指定)
```
