# 1周期サンプリング処理フロー（時系列）

- **対応 R / F**：`R-1, R-2, R-4, R-6, R-7, R-8` / `F-1.1〜1.3, F-1.5, F-2.1〜2.3, F-4.1, F-5.1, F-6.1, F-7.5, F-8.1`
- **テーマ**：1.0 秒周期の収集・履歴蓄積・しきい値判定・ローカル通知・UI 描画までの処理順序
- **図法の選定理由**：バックグラウンド収集からメインスレッドでの状態更新・通知・描画までの時系列と受け渡しデータを明確にするため、`sequenceDiagram` を選定。
- **粒度**：実行時の主要コンポーネント単位

```mermaid
sequenceDiagram
    autonumber
    participant Worker as SnapshotWorker (1.0秒タイマー / 背景キュー)
    participant Collector as SystemSnapshotCollector (収集層)
    participant OS as macOS API / HID センサー
    participant Delegate as AppDelegate (MainActor制御)
    participant Buffer as SnapshotBuffer (直近60件)
    participant Evaluator as AlertEvaluator (しきい値判定)
    participant Notifier as LocalAlertNotifier (ローカル通知)
    participant Renderer as MonitorRenderer (UI表示層)

    loop 1.0秒ごと
        Worker->>Collector: 収集トリガー (timestamp)
        Collector->>OS: Read-Only 計測要求 (CPU/GPU/Mem/Disk/Net/Batt/Temp/Proc/Sensor/Self)
        OS-->>Collector: 各種生メトリクス・センサー値
        Collector-->>Worker: 統合済み SystemSnapshot
        Worker->>Delegate: スナップショット配信 (SystemSnapshot)

        Delegate->>Buffer: 履歴追記要求 (SystemSnapshot)
        Delegate->>Evaluator: しきい値評価要求 (SystemSnapshot)
        Evaluator-->>Delegate: 発火イベント一覧 (AlertEvent配列)

        opt 発火イベントが1件以上ある場合
            Delegate->>Notifier: ローカル通知配信依頼 (AlertEvent配列)
            Delegate->>Renderer: パネル内バナー表示依頼 (最新 AlertEvent)
        end

        Delegate->>Buffer: 履歴取得要求
        Buffer-->>Delegate: 直近60秒履歴 (SystemSnapshot配列)
        Delegate->>Renderer: 描画更新要求 (latest + 60秒履歴)
    end
```
