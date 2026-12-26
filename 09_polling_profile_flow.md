# 動的ポーリング・収集プロファイル判定フロー（`F-7.1〜7.4` / `F-8.2`）

- **対応 R / F**：`R-7, R-8` / `F-7.1, F-7.2, F-7.3, F-7.4, F-8.2`
- **テーマ**：ユーザー設定・低電力モード・パネル開閉＆タブ選択・センサー可否から、実効更新間隔と収集対象を決定する判定ロジック
- **図法の選定理由**：複数の状態条件（低電力モード・パネル開閉・タブ選択・初回診断結果）による分岐と最終プロファイルの決定手順を明確にするため、`flowchart TD` を選定。
- **粒度**：設定・OS状態判定・収集プロファイル単位

```mermaid
flowchart TD
    Settings["MonitorSettings 読込 (3s / 5s / 10s + モジュール設定)"] -->|"ユーザー設定間隔"| LowPower{"macOS 低電力モード ON? (F-7.4)"}
    LowPower -->|"はい (自動省電力)"| Interval10["実効更新間隔 = 10秒"]
    LowPower -->|"いいえ (設定優先)"| IntervalUser["実効更新間隔 = ユーザー設定 (3秒 / 5秒 / 10秒)"]

    Interval10 -->|"実効間隔"| PanelState{"詳細パネル表示中? (F-7.3)"}
    IntervalUser -->|"実効間隔"| PanelState

    PanelState -->|"いいえ (パネル閉)"| LightProfile["軽量収集プロファイル (CPU/Mem/Temp/Batt/Self + 左右設定項目)"]
    PanelState -->|"はい (概要 / 設定タブ)"| OverviewProfile["概要収集プロファイル (有効なリソース指標 + 履歴グラフ用)"]
    PanelState -->|"はい (詳細・センサー タブ)"| FullProfile["フル収集プロファイル (全有効モジュール + 上位プロセス + 測定可能センサー)"]

    LightProfile -->|"収集指示 (interval + 対象一覧)"| Worker["SnapshotWorker タイマー更新・収集実行"]
    OverviewProfile -->|"収集指示 (interval + 対象一覧)"| Worker
    FullProfile -->|"収集指示 (interval + 対象一覧)"| Worker
```
