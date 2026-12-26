# しきい値アラート判定の状態遷移図（種別単位）

- **対応 R / F**：`R-1` / `F-1.5`
- **テーマ**：`AlertEvaluator`（`F-1.5`）における単一アラート種別の連続超過カウントと 300 秒クールダウン制御
- **図法の選定理由**：10 秒連続超過（CPU・温度）や即時発火（メモリ・バッテリー）、欠損値リセット、300 秒間の再通知抑止といった状態依存ルールを明確にするため、`stateDiagram-v2` を選定。
- **粒度**：単一アラート種別の評価状態単位

```mermaid
stateDiagram-v2
    state "通常待機 (連続カウント 0)" as Normal
    state "連続超過カウント中 (1〜9秒)" as Counting
    state "発火済み・クールダウン中 (300秒抑止)" as Cooldown

    [*] --> Normal : 評価器初期化 / reset実行
    Normal --> Counting : しきい値超過 (必要連続数 > 1 の1回目)
    Normal --> Cooldown : しきい値超過 (即時条件達成 → AlertEvent発行)
    Counting --> Counting : しきい値超過継続 (連続数 < 必要数)
    Counting --> Cooldown : 必要連続数に到達 (10秒連続 → AlertEvent発行)
    Counting --> Normal : しきい値未満 / 欠損値・無効値 (連続数リセット)
    Cooldown --> Cooldown : 300秒未満 (通知抑止 / 正常値なら連続数リセット)
    Cooldown --> Normal : 300秒経過かつ未超過 (再判定可能へ復帰)
    Cooldown --> Cooldown : 300秒経過かつ連続超過中 (AlertEvent再発行・タイマー更新)
```
