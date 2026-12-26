# 表示レンダラー分離構造図（UI 差し替え境界）

- **対応 R / F**：`R-3, R-5, R-10` / `F-3.1, F-3.5, F-5.1, F-5.2〜5.5, F-10.4`
- **テーマ**：`F-5.1` 描画インターフェース分離と、将来のアニメーション表現（`F-5.2〜5.5`）の拡張ポイント
- **図法の選定理由**：`MonitorRenderer` プロトコルに対する具象ストアと SwiftUI ビューの役割分担、および将来の差し替え可能性を示すため、`classDiagram` を選定。
- **粒度**：UI プレゼンテーション境界の型（protocol / renderer / view）単位

```mermaid
classDiagram
    class MonitorRenderer {
        <<protocol>>
        +render(latest: SystemSnapshot, history: Array~SystemSnapshot~)
    }

    class NotchCompactRenderer {
        +SystemSnapshot? latestSnapshot
        +Bool isPinned
        +render(latest, history)
    }

    class PinnedPanelRenderer {
        +SystemSnapshot? latestSnapshot
        +Array~SystemSnapshot~ history
        +AlertEvent? latestAlert
        +render(latest, history)
        +recordAlert(event: AlertEvent)
    }

    class RunCatFutureRenderer {
        <<future F-5.2-5.5>>
        +render(latest, history)
    }

    class NotchCompactView {
        <<SwiftUI View>>
    }

    class PinnedPanelView {
        <<SwiftUI View>>
    }

    MonitorRenderer <|.. NotchCompactRenderer : 準拠 (ノッチ左右表示用)
    MonitorRenderer <|.. PinnedPanelRenderer : 準拠 (詳細パネル表示用)
    MonitorRenderer <|.. RunCatFutureRenderer : 将来準拠 (アニメーション表示用)
    NotchCompactRenderer --> NotchCompactView : 公開状態 (latestSnapshot, isPinned) を配信
    PinnedPanelRenderer --> PinnedPanelView : 公開状態 (latestSnapshot, history, latestAlert) を配信
```
