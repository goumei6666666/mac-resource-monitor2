# モジュール構成・依存境界図（静的構成）

- **対応 R / F**：`R-1〜R-8, R-10` / `F-5.1`（UI分離）, `F-6.1`（Read-Only）, `F-8.1`（外部通信ゼロ）, `F-10.4`（ログイン項目管理）
- **テーマ**：SwiftPM の 4 ターゲット構成と macOS 外部境界における依存制約（`F-5.1` UI分離・`F-6.1` Read-Only・`F-8.1` 外部通信ゼロ）
- **図法の選定理由**：レイヤー間の依存方向と外部サブシステムとの境界（外部ネットワークを持たないこと、UI が OS API に依存しないこと）を俯瞰するため、C4 コンテナ図に相当する `flowchart TB` を選定。
- **粒度**：SwiftPM ターゲット／macOS サブシステム単位

```mermaid
flowchart TB
    subgraph AppBoundary["NotchMonitor アプリ境界 (ローカル完結 / 外部通信ゼロ: F-8.1)"]
        App["NotchMonitor (App層 / AppKit)"]
        Collectors["NotchMonitorCollectors (収集層)"]
        Core["NotchMonitorCore (ドメイン・履歴・判定層)"]
        UI["NotchMonitorUI (表示層 / SwiftUI)"]
    end

    subgraph MacOS["macOS / ハードウェア境界"]
        OS_HW["macOS カーネル / IOKit / HID センサー"]
        OS_Notify["macOS 通知センター (UserNotifications)"]
        OS_SM["macOS ログイン項目管理 (ServiceManagement)"]
    end

    App -->|"収集実行依頼・ライフサイクル制御"| Collectors
    App -->|"スナップショット蓄積・しきい値評価依頼"| Core
    App -->|"最新値・履歴データ配信・表示切替指示"| UI
    App -->|"ローカル通知リクエスト (AlertEvent)"| OS_Notify
    App -->|"自動起動登録・解除要求 (F-10.4)"| OS_SM
    Collectors -->|"ドメインモデル・SnapshotProviding 参照"| Core
    Collectors -->|"Read-Only 統計・センサー読み取り要求 (F-6.1)"| OS_HW
    UI -->|"ドメインモデル・MonitorRenderer 参照のみ (F-5.1)"| Core
```
