# 詳細パネル3タブ構成・表示カスタマイズ連動図（`F-3.3` / `F-3.4`）

- **対応 R / F**：`R-3, R-7, R-8` / `F-3.3, F-3.4, F-7.2, F-7.3, F-8.2`
- **テーマ**：`設定` タブでの表示項目変更とアクティブタブ切替が、`settings.json`・収集プロファイル・UI 描画へ波及する流れ
- **図法の選定理由**：UI 操作（設定変更・タブ選択）が設定保存・収集対象最適化・描画更新へどう連動するかを俯瞰するため、`flowchart LR` を選定。
- **粒度**：UI タブ操作・設定ストア・App 統括・収集層・レンダラー単位

```mermaid
flowchart LR
    SettingsTab["設定タブ操作 (F-3.3 / F-3.4)"] -->|"左右4枠選択・ブロックON/OFF変更"| SettingsStore["SettingsStore (settings.json 原子保存: F-8.2)"]
    SettingsStore -->|"更新済み MonitorSettings"| AppCtrl["AppDelegate (設定・タブ状態統括)"]
    TabSwitch["タブ切替操作 (概要 / 詳細・センサー / 設定)"] -->|"選択中タブID"| AppCtrl

    AppCtrl -->|"有効モジュール + 選択タブに応じた収集プロファイル (F-7.2 / F-7.3)"| Worker["SnapshotWorker / Collectors (不要収集を休止)"]
    AppCtrl -->|"左右4枠割り当て + 待機/アニメ設定"| CompactUI["NotchCompactRenderer (ノッチ左右表示)"]
    AppCtrl -->|"選択中タブ + 表示ブロック設定 + 測定可能センサー"| PinnedUI["PinnedPanelRenderer (3タブ詳細パネル)"]
```
