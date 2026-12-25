# macOS ノッチ常駐型ハードウェアモニター 仕様書（R・F・L 最終確定版）

## 1. プロジェクト概要・コンセプト
* **目的**：macOS上でハードウェアやシステムの状態を、Windowsのタスクマネージャー並みに気楽かつ直感的に常時確認できるツールを作る。
* **対象環境**：**M2 MacBook Air**（Apple Silicon / ファンレス / ノッチ搭載機）単体を対象とする。
* **独自性**：一般的なリソース監視にとどまらず、MacBook Airに内蔵された**物理・環境センサー（加速度・ジャイロ・環境光・ヒンジ角度）**まで統合して取得・可視化する。
* **進め方**：RFL（Requirement / Function / Logic）の順で仕様を確定済み。次は実装フェーズへ移行する。

---

## 2. R：要求定義（Requirement）

### 機能要求（何を見たいか・どう使いたいか）
* **R-1：内部リソースの網羅的な監視**
  * CPU（全体・コア別・内訳）、GPU、メモリ（使用量・圧迫度・Swap）、ストレージ（容量・I/O）、ネットワーク（速度・通信量・接続情報）、バッテリー／電源、温度センサー、プロセス上位、稼働時間を把握できること。
* **R-2：物理・環境センサーの監視（差別化要素）**
  * 加速度／ジャイロ、環境光（照度）、ヒンジ角度（ディスプレイ開閉角度）など、本体に備わる物理・環境センサーの値を取得・確認できること。
* **R-3：ノッチUIの活用**
  * 普段はノッチ周りに最小限の情報だけを控えめに表示し、メニューバーの横幅を圧迫しないこと。
  * 操作時（クリック等）に詳細パネルを確認できること。
* **R-4：履歴データのローカル蓄積と振り返り**
  * 現在のリアルタイム値だけでなく、直近の推移データを保持し、振り返れること。
* **R-5：将来の表現拡張（RunCat風アニメーション）**
  * 初期段階は数値・ゲージ・グラフによる表示でよいが、将来的に負荷やセンサー値に連動するアニメーションを載せられる余地を残すこと。

### 非機能要求・制約条件（どうあってほしいか／やらないこと）
* **R-6：完全読み取り専用（非侵襲）**
  * OSやハードウェアへの書き込み・制御（ファン制御など）は行わないこと。
* **R-7：軽量・低負荷な動作**
  * 監視アプリ自体がCPUやバッテリーを過剰に消費しないこと。
* **R-8：プライバシー・ローカル完結**
  * 監視データや履歴はすべて端末内（ローカル）に留め、外部へ送信しないこと。
* **R-9：環境差異への配慮**
  * （検討の結果、M2 MacBook Air単体利用に割り切り、関連機能はすべて見送り・対象外）

### R同士の関係性・トレードオフ
* **唯一のトレードオフ：`R-1 / R-2`（網羅＆物理センサー取得） × `R-7`（軽量・低負荷）**
  * 全項目を高頻度で取得するとCPU・バッテリーを消費する。
  * 初期実装では **`F-7.5`（自身の負荷可視化）** を入れて実測し、必要であれば保留中の `F-7.1`〜`F-7.4`（動的ポーリングや休止機能）を導入する判断基準とする。

---

## 3. F：機能定義（Function）仕分け結果

### 3.1 初期実装（MVP）に採用する機能

| 対応R | 機能ID | 機能名 | 概要 |
| :--- | :--- | :--- | :--- |
| R-1 | **F-1.1** | 統合スナップショット収集機能 | CPU・GPU・メモリ・ストレージ・ネットワーク・バッテリー・温度等の最新値を一括取得し、単一データとして管理する。 |
| R-1 | **F-1.2** | 内訳・コア別詳細取得機能 | CPUのUser/System/Idle内訳やP/Eコア別負荷、メモリ圧迫度・Swap、ディスクI/Oなどの深掘り指標を取得する。 |
| R-1 | **F-1.3** | プロセス上位ランキング機能 | 現在CPUやメモリを多く消費しているアプリ・プロセスを抽出する（CPU上位5件・メモリ上位5件）。 |
| R-1 | **F-1.5** | しきい値アラート通知機能 | CPU使用率・メモリ圧迫度・温度などが指定値を超えた際にmacOSローカル通知を出す。 |
| R-2 | **F-2.1** | 加速度・ジャイロ取得機能 | 本体の3軸加速度・角速度・傾きをリアルタイムに取得する。 |
| R-2 | **F-2.2** | 環境光（照度）取得機能 | 内蔵環境光センサーから周囲の明るさを取得し、画面輝度と並べて確認できるようにする。 |
| R-2 | **F-2.3** | ヒンジ角度取得機能 | ディスプレイの開閉角度（度）を取得し、数値や簡易的な角度グラフィックで表示する。 |
| R-3 | **F-3.1** | ノッチ統合コンパクト表示機能 | 通常時、ノッチの左右に最小限の数値（左：CPU・温度／右：MEM・バッテリー）を表示する。 |
| R-3 | **F-3.5** | ピン留め・固定表示機能 | 詳細をずっと眺めたいときに、ノッチ下部の詳細パネルを閉じないように固定表示する。 |
| R-4 | **F-4.1** | 短期リングバッファ保持機能 | 直近60秒の1秒粒度データをメモリ上に保持し、リアルタイムのスパークライン描画に使う。 |
| R-5 | **F-5.1** | 表示レンダラー分離構造 | データ取得層とUI描画層を明確に分け、数値・ゲージ・アニメーションを差し替え可能にする。 |
| R-6 | **F-6.1** | Read-Only API設計徹底 | システム設定・クロック・電力・ファン等への書き込み処理を持たず、取得系APIのみで完結させる。 |
| R-7 | **F-7.5** | 自身の負荷可視化機能 | 初期デバッグ・確認用に、この監視アプリ自身のCPU使用率・メモリ消費量を小さく確認できる。 |
| R-8 | **F-8.1** | 外部通信ゼロ設計 | アナリティクス・クラッシュレポート・外部APIへの送信を一切行わない。 |

### 3.2 後回し・保留（別途実装／今後の拡張）

| 対応R | 機能ID | 機能名 | ステータス |
| :--- | :--- | :--- | :--- |
| R-2 | **F-2.5** | センサー別取得テスト・フォールバック機能 | 優先度低（後回し） |
| R-3 | **F-3.2** | ノッチ展開・収納アニメーション機能 | 優先度低（後回し） |
| R-3 | **F-3.3** | タブ切り替えダッシュボード機能 | 優先度低（後回し） |
| R-3 | **F-3.4** | 表示項目・レイアウトカスタマイズ機能 | 優先度低（後回し） |
| R-4 | **F-4.2** | ローカルDB永続化機能 | 保留（実運用後に判断） |
| R-4 | **F-4.3** | 自動間引き（ダウンサンプリング）機能 | 保留（実運用後に判断） |
| R-4 | **F-4.4** | 履歴グラフ閲覧・期間切替機能 | 保留（実運用後に判断） |
| R-5 | **F-5.2** | アニメーションスロット予約機能 | 優先度低（今後の拡張） |
| R-5 | **F-5.3** | 負荷連動パラメータ変換機能 | 優先度低（今後の拡張） |
| R-5 | **F-5.4** | 物理センサー連動フック機能 | 優先度低（今後の拡張） |
| R-5 | **F-5.5** | 外部テーマ／アセット読み込み準備 | 優先度低（今後の拡張） |
| R-7 | **F-7.1** | 動的ポーリング間隔制御機能 | 保留（実測後に判断） |
| R-7 | **F-7.2** | モジュール単位ON/OFF機能 | 保留（実測後に判断） |
| R-7 | **F-7.3** | タブ連動センサー休止機能 | 保留（実測後に判断） |
| R-7 | **F-7.4** | 省電力モード連動機能 | 保留（実測後に判断） |
| R-8 | **F-8.2** | ローカル設定管理機能 | 別途実装枠 |

### 3.3 見送り・除外

| 対応R | 機能ID | 機能名 | 理由・備考 |
| :--- | :--- | :--- | :--- |
| R-1 | **F-1.4** | 周辺機器バッテリー取得機能 | 不要のため見送り |
| R-2 | **F-2.4** | 簡易イベント検知機能 | 不要のため見送り |
| R-4 | **F-4.5** | 自動ローテーション・手動クリア機能 | 不要のため見送り |
| R-6 | **F-6.2〜6.5** | ファン関連除外・権限UI・安全停止・クリーン処理 | システムに関わる項目のため除外 |
| R-8 | **F-8.3〜8.5** | 手動エクスポート・機密情報マスク・全データ初期化 | 不要のため見送り |
| R-9 | **F-9.1〜9.5** | 環境差異への配慮すべて | M2 MacBook Air単体利用前提のため見送り |

---

## 4. L：論理・構造・UI設計（Logic / Layout / Tech）

### 4.1 処理フロー概要（4ステップ）
1. **Trigger（タイマー発火）**：`1.0秒` 間隔で処理を開始。※将来 `F-7.1` を差し込む。
2. **Collect（取得・Read-Only）**：内部リソース・プロセス上位・物理/環境センサー・自アプリ負荷を並列取得し、1つの `SystemSnapshot` に統合する。
3. **Process & Store（保持・判定）**：直近60秒のリングバッファ（`F-4.1`）へ追加し、しきい値超過時は通知（`F-1.5`）を出す。※将来 `F-4.2`（DB保存）を追加。
4. **Render（表示）**：UI描画層（`F-5.1`）はOSを直接見ず、渡されたデータのみをコンパクト表示（`F-3.1`）やピン留め表示（`F-3.5`）へ描画する。

### 4.2 更新・通知・保持の具体ルール
* **ポーリング間隔**：`1.0秒` 固定（直近60秒のリングバッファ `F-4.1` と1対1で対応）
* **プロセス上位取得件数（`F-1.3`）**：CPU上位 `5件` ＋ メモリ上位 `5件`
* **しきい値アラート通知条件（`F-1.5`）**：
  * **CPU使用率**：90%以上が 10秒連続
  * **温度**：95°C以上が 10秒連続
  * **メモリ**：使用率90%以上（またはプレッシャーが Critical）
  * **バッテリー**：20%以下（放電時のみ）
  * **クールダウン**：同一項目の再通知は最低 5分間（300秒）空ける

### 4.3 技術スタック・API方針
* **アプリ基盤**：**Swift + SwiftUI + AppKit（`NSPanel`）**
  * ノッチ周辺への常駐表示・フローティング・クリック透過制御を `NSPanel` で行い、UI描画は SwiftUI で実装。
* **内部リソース取得（Read-Only）**：
  * CPU / メモリ / スワップ：Darwin / Mach API（`host_statistics`、`host_processor_info`）
  * 自プロセス負荷（`F-7.5`）：`task_info`（`TASK_VM_INFO` 等）
  * GPU / 温度 / 電力：`IOKit`（`IOAccelerator`、SMC読み取り、`IOReport` 等）
  * Disk / Net：`IOKit` / `getifaddrs`
  * プロセス上位（`F-1.3`）：`proc_listallpids` ＋ `proc_pidinfo`（libproc）
  * バッテリー：`IOPowerSources`
* **物理・環境センサー取得（`F-2.1`〜`2.3`）**：
  * 環境光（照度）：`IOKit`（`AppleLMUController` / `IOHIDEventSystem`）
  * ヒンジ角度：`IOKit`（`IOHIDServiceClient` / Lid Angle Sensor）
  * 加速度・ジャイロ：公開APIがないため、`IOKit` / `HID` 経由での取得を検証（スパイク）後に本組み込み
* **通知（`F-1.5`）**：`UserNotifications` フレームワーク（ローカル通知のみ）

### 4.4 UIレイアウト（確定版）

#### ① コンパクト表示（`F-3.1`：普段の状態）
```text
  [ CPU 24% | 58°C ]   (=== ノッチ ===)   [ MEM 62% | 84% ]
```
* **左エリア**：`CPU %` ＋ `最高温度 (°C)`
* **右エリア**：`MEM %` ＋ `バッテリー %`
* **表示ルール**：横幅のガタつき防止のため等幅数字（`monospacedDigit`）を使用。
* **操作**：左右いずれかのエリアをクリックすると、ピン留め表示を開閉する。

#### ② ピン留め表示（`F-3.5`：開きっぱなしの詳細状態）
幅 `340〜380pt` 程度の1枚パネルをノッチ直下に表示し、全項目を縦並びで確認できる構成とする。

```text
+----------------------------------------------------+
| [📌 固定解除]  Notch Monitor    App: 0.4% / 28MB   |  ← ヘッダー（F-7.5 自アプリ負荷）
+----------------------------------------------------+
| CPU  24%   [|||||          ]  User 18% / Sys 6%    |  ← リソース概要（F-1.2）
| Cores: P[■□■□] E[□□□□]        Temp: 58°C           |
| GPU  12%   [||             ]                       |
| MEM  62%   [||||||||||     ]  Normal / Swap 0.2GB  |
| Disk R: 12 MB/s  W: 4 MB/s                         |
| Net  ↓ 1.2 MB/s  ↑ 0.1 MB/s                        |
| Batt 84% (Discharging)                             |
+----------------------------------------------------+
| History (60s)                                      |  ← 短期リングバッファ（F-4.1）
| CPU [  ▁▂▃▄▃▂▁▁▂▃▅▆▄▂  ]  MEM [ ▅▅▅▅▆▆▆▆▆▅▅▅▅ ]   |
+----------------------------------------------------+
| Top Processes (CPU / MEM)                          |  ← プロセス上位（F-1.3）
| 1. Xcode       14.2% | 1. WindowServer   1.4 GB    |
| 2. Safari       4.8% | 2. Safari         1.1 GB    |
| 3. (〜5件まで表示)                                  |
+----------------------------------------------------+
| Sensors                                            |  ← 物理・環境センサー（F-2.1〜2.3）
| Accel: (0.01, -0.02, 0.99)   Gyro: (0.0, 0.1, 0.0) |
| Light: 240 lux               Hinge: 108°           |
+----------------------------------------------------+
```

### 4.5 コンポーネント構成図（依存関係と制約のチェック）
```mermaid
flowchart TB
    subgraph External["macOS / ハードウェア（Read-Only対象）"]
        OS_Res["内部リソースAPI<br/>(CPU/GPU/Mem/Disk/Net/Temp/Power)"]
        OS_Proc["プロセス一覧API<br/>(Top 5)"]
        OS_Sensor["物理・環境センサー<br/>(加速度/ジャイロ/環境光/ヒンジ)"]
        OS_Self["自プロセス情報<br/>(CPU/Mem)"]
        OS_Notify["macOS 通知センター"]
    end

    subgraph Core["Core層（データ取得・保持）"]
        Timer["Timer<br/>(1.0秒固定 / 将来 F-7.1)"]
        Collector["Collector<br/>(F-1.1 統合収集 / F-6.1 Read-Only)"]
        Buffer["SnapshotBuffer<br/>(F-4.1 直近60秒)"]
        Alert["AlertEvaluator<br/>(F-1.5 しきい値判定)"]
    end

    subgraph UI["UI層（表示のみ・OS非依存: F-5.1）"]
        Interface["MonitorRenderer<br/>(インターフェース)"]
        Compact["NotchCompactRenderer<br/>(F-3.1 ノッチ左右)"]
        Pinned["PinnedPanelRenderer<br/>(F-3.5 ピン留め固定)"]
        FutureAnim["RunCatFutureRenderer<br/>(将来 F-5.2〜5.5)"]
    end

    Timer --> Collector
    OS_Res -. "Read-Only" .-> Collector
    OS_Proc -. "Read-Only" .-> Collector
    OS_Sensor -. "Read-Only" .-> Collector
    OS_Self -. "Read-Only" .-> Collector

    Collector --> Buffer
    Collector --> Alert
    Alert --> OS_Notify

    Buffer --> Interface
    Interface --> Compact
    Interface --> Pinned
    Interface -. "将来差し替え" .-> FutureAnim

    NoNet["外部ネットワーク通信<br/>(F-8.1: 実装なし)"]
    style NoNet fill:#ffebee,stroke:#c62828,stroke-dasharray: 5 5,color:#b71c1c
```

### 4.6 シーケンス図（1周期ごとの時系列）
```mermaid
sequenceDiagram
    autonumber
    participant Timer as タイマー<br/>(1.0秒固定 / 将来 F-7.1)
    participant Collector as 収集モジュール<br/>(F-1.1 / F-6.1)
    participant OS as macOS API / センサー
    participant Buffer as 短期リングバッファ<br/>(F-4.1: 直近60秒)
    participant Alert as しきい値判定<br/>(F-1.5)
    participant UI as 表示レンダラー<br/>(F-5.1 / F-3.1, F-3.5)

    loop 1.0秒ごと
        Timer->>Collector: 収集トリガー発火

        par 並列取得（Read-Only）
            Collector->>OS: 内部リソース取得 (F-1.2)
            OS-->>Collector: 内部リソース値
        and
            Collector->>OS: プロセス上位取得 (F-1.3: 各5件)
            OS-->>Collector: プロセス一覧
        and
            Collector->>OS: 物理・環境センサー取得 (F-2.1〜2.3)
            OS-->>Collector: センサー値
        and
            Collector->>OS: 自アプリ負荷取得 (F-7.5)
            OS-->>Collector: 自アプリ負荷値
        end

        Note over Collector: 1つの SystemSnapshot に統合<br/>(外部通信ゼロ: F-8.1)

        Collector->>Buffer: スナップショットを追加
        Collector->>Alert: 最新スナップショットを評価
        opt しきい値超過（10秒連続等 / クールダウン300秒）
            Alert->>OS: macOSローカル通知を送信
        end

        Buffer-->>UI: 最新値 ＋ 60秒履歴を配信
        UI->>UI: ノッチ(F-3.1) / 固定(F-3.5)を描画
    end
```

### 4.7 クラス図（データの箱とインターフェース）
```mermaid
classDiagram
    class SystemSnapshot {
        +Date timestamp
        +ResourceMetrics resources
        +List~ProcessEntry~ topCpuProcesses
        +List~ProcessEntry~ topMemProcesses
        +SensorMetrics sensors
        +SelfMetrics selfLoad
    }

    class ResourceMetrics {
        +double cpuTotal
        +double cpuUser
        +double cpuSystem
        +double[] cpuCores
        +double gpuUsage
        +double memoryUsedRatio
        +String memoryPressure
        +double swapUsedBytes
        +double diskReadBps
        +double diskWriteBps
        +double netInBps
        +double netOutBps
        +double temperatureMax
        +double batteryPercent
        +bool isCharging
    }

    class ProcessEntry {
        +int pid
        +String name
        +double cpuPercent
        +double memoryBytes
    }

    class SensorMetrics {
        +Vector3 accelerometer
        +Vector3 gyroscope
        +double ambientLightLux
        +double hingeAngleDeg
    }

    class SelfMetrics {
        +double cpuPercent
        +double memoryBytes
    }

    class SnapshotBuffer {
        -int maxCapacity = 60
        -List~SystemSnapshot~ history
        +append(SystemSnapshot snapshot)
        +latest() SystemSnapshot
        +getHistory() List~SystemSnapshot~
    }

    class MonitorRenderer {
        <<interface>>
        +render(SystemSnapshot latest, List~SystemSnapshot~ history)
    }

    class NotchCompactRenderer {
        +render(latest, history)
    }

    class PinnedPanelRenderer {
        +render(latest, history)
    }

    class RunCatFutureRenderer {
        <<future F-5.2〜5.5>>
        +render(latest, history)
    }

    SystemSnapshot *-- ResourceMetrics
    SystemSnapshot *-- ProcessEntry
    SystemSnapshot *-- SensorMetrics
    SystemSnapshot *-- SelfMetrics
    SnapshotBuffer o-- SystemSnapshot
    MonitorRenderer <|.. NotchCompactRenderer
    MonitorRenderer <|.. PinnedPanelRenderer
    MonitorRenderer <|.. RunCatFutureRenderer
    SnapshotBuffer ..> MonitorRenderer : データを渡すだけ
```

### 4.8 画面の状態遷移（MVP版のシンプル整理）
現在のMVP（初期実装）では、画面の状態は以下の2つの往復のみとする。

* **コンパクト表示（`F-3.1`）**：起動直後の通常状態。ノッチ左右に最小限の数値を表示。
* **ピン留め表示（`F-3.5`）**：詳細を常時確認するための固定表示状態。
* **切り替えルール**：
  * コンパクト表示 → ピン留め表示：ノッチ左右エリアをクリック
  * ピン留め表示 → コンパクト表示：ヘッダーの「固定解除」ボタンをクリック
* *※ホバー展開（`F-3.2`）、タブ切替（`F-3.3`）、RunCat風アニメーション（`F-5.2`）は将来拡張枠のためMVPの状態遷移からは除外。*

---

## 5. 検証・テスト方針（最小限チェックリスト）

### 5.1 実機スパイク（取得確認）※最優先
* **対象**：`F-2.1〜2.3`（加速度・ジャイロ・環境光・ヒンジ角度）、`F-1.2`（温度・GPU）
* **確認内容**：M2 MacBook Air 実機上で、本体を傾ける・環境光センサーを手で覆う・フタを開閉したときに値が正しく追従して変化するか確認する。

### 5.2 Unit Test（ロジック確認）
* **短期リングバッファ（`F-4.1`）**：61件目を追加した際に最古データが破棄され、常に最新60件が維持されること。
* **アラート判定（`F-1.5`）**：しきい値超過が9秒間では発火せず10秒連続で発火すること。発火後300秒以内は同一項目の通知が再発火しないこと。

### 5.3 実機UI・負荷確認
* **ノッチ表示（`F-3.1` / `F-3.5`）**：ノッチ本体や他メニューバーアイコンと重ならないこと。クリックによるピン留め開閉がスムーズに動作すること。
* **自アプリ負荷（`F-7.5`）**：1.0秒ポーリングで一定時間稼働させた際のCPU使用率・メモリ消費量が許容範囲に収まっていること（重ければ保留中の `F-7.1`〜`F-7.3` の導入を検討する）。

---

## 6. 起動・配布・運用方針（追記）

### 6.1 起動スタイル（開発〜日常利用）
* **`.app` バンドルとしてのダブルクリック起動**：Windows における「デスクトップ配置／タスクバー登録からの起動」に相当する体験として、`/Applications/NotchMonitor.app` へ配置し、**Dock 登録・Finder ダブルクリック・Spotlight** から起動できるようにする。
* **今後の起動体験仕上げ項目（未実装）**：
  * カスタムアプリアイコン（`AppIcon.icns`）の作成と `.app` への埋め込み
  * 起動中に再度アイコンをクリック／ダブルクリックした際、二重起動せずピン留め詳細パネルを開く挙動（`applicationShouldHandleReopen`）
  * `scripts/build-app.sh` への `/Applications` インストールオプション追加

### 6.2 ログイン時自動起動の方針
* **自動起動はアプリ完成後に導入する**（開発中は手動起動のままにする）。
* 完成後は macOS 標準の `SMAppService.mainApp` 等を用いて、ユーザーが任意に ON/OFF できる構成とする。

---

## 7. 現在の実装状況（2026-12-26 時点）

### 7.1 MVP 機能の実装ステータス

| 機能ID | 機能名 | 状態 | 実装箇所・備考 |
| :--- | :--- | :---: | :--- |
| **F-1.1** | 統合スナップショット収集 | 完了 | `Sources/Collectors/SystemSnapshotCollector.swift`（1.0秒周期でバックグラウンド直列キュー収集） |
| **F-1.2** | 内訳・コア別詳細取得 | 完了 | `CPUMetricsCollector`（P4+E4コア・User/Sys）、`MemoryMetricsCollector`（使用率・圧迫度・Swap）、`GPUMetricsCollector`、`DiskMetricsCollector`（I/O＋容量）、`NetworkMetricsCollector`（速度＋IF名）、`BatteryMetricsCollector`、`TemperatureMetricsCollector`、稼働時間（Uptime） |
| **F-1.3** | プロセス上位ランキング | 完了 | `ProcessMetricsCollector.swift`（`libproc` により CPU 上位5件・メモリ上位5件。※`sudo` なし制約により一部 root プロセスは対象外） |
| **F-1.5** | しきい値アラート通知 | 完了 | `AlertEvaluator.swift`（CPU 90%/温度 95°C の10秒連続、メモリ 90% or Critical、バッテリー 20%以下放電時、300秒クールダウン）＋ `LocalAlertNotifier.swift`（`.app` バンドル起動時に `UserNotifications` 配信＋パネル内バナー表示＋右クリックからテスト通知可） |
| **F-2.1** | 加速度・ジャイロ取得 | 制約あり | HID サービス（`0xFF00/0x0003`, `0x0009`）存在を確認済み。完全 Read-Only（F-6.1）を守るため有効化書き込みを行わず受動読み取りのみ実装（未配信時は `N/A` 表示） |
| **F-2.2** | 環境光（照度）取得 | 完了 | `SensorMetricsCollector.swift`（ALS `0xFF00/0x0004` の lux ＋ `DisplayServicesGetBrightness` 画面輝度を並記） |
| **F-2.3** | ヒンジ角度取得 | 完了 | `SensorMetricsCollector.swift`（Lid Angle Sensor `0x0020/0x008A` の Feature Report 読み取り）＋ `PinnedPanelView.swift` に角度連動グラフィック表示 |
| **F-3.1** | ノッチ統合コンパクト表示 | 完了 | `NotchCompactView.swift`（左: CPU%/温度、右: MEM%/バッテリー%、`monospacedDigit()`、非アクティブ型 `NSPanel`） |
| **F-3.5** | ピン留め・固定表示 | 完了 | `PinnedPanelView.swift`（幅 `368pt`、`固定解除` ボタン・終了ボタン付き）＋ `AppDelegate.swift` |
| **F-4.1** | 短期リングバッファ保持 | 完了 | `SnapshotBuffer.swift`（直近60件 O(1) リングバッファ）＋ `PinnedPanelView` の60秒スパークライン |
| **F-5.1** | 表示レンダラー分離構造 | 完了 | `MonitorRenderer` プロトコル＋ SwiftPM ターゲット分離（`NotchMonitorUI` は `NotchMonitorCore` のみに依存し OS API 非参照をコンパイル時強制） |
| **F-6.1** | Read-Only API 設計徹底 | 完了 | OS・ハードウェア書き込み／制御 API ゼロ、`sudo` 不要 |
| **F-7.5** | 自身の負荷可視化 | 完了 | `SelfMetricsCollector.swift`（`task_info` で自アプリの CPU%・物理メモリ消費量をヘッダーに表示） |
| **F-8.1** | 外部通信ゼロ設計 | 完了 | 外部依存パッケージゼロ（`dependencies: []`）、ネットワーク送信処理ゼロ |

### 7.2 実装済みモジュール構成
* **`NotchMonitorCore`** (`Sources/Core/`): データモデル5種、`SnapshotBuffer`、`AlertEvaluator`、`MonitorRenderer`、`DummySnapshotGenerator`（`Foundation` のみ依存）
* **`NotchMonitorCollectors`** (`Sources/Collectors/`): 全10種の Read-Only 収集モジュールと `SystemSnapshotCollector`
* **`NotchMonitorUI`** (`Sources/UI/`): `NotchCompactRenderer` / `PinnedPanelRenderer`、`NotchCompactView`、`PinnedPanelView`（`SwiftUI` + `NotchMonitorCore` のみ依存）
* **`NotchMonitor`** (`Sources/App/`): `AppDelegate`、`NotchLayout`、`LocalAlertNotifier`、`main.swift`（`--dummy` 引数でダミーモード切替可）
* **`CoreTests`** (`Tests/CoreTests/`): `SnapshotBufferTests`、`AlertEvaluatorTests`、`CollectorParsingTests`
* **パッケージング** (`scripts/build-app.sh`): Release ビルド、`Info.plist`（`LSUIElement = true`）、アドホック署名付きで `dist/NotchMonitor.app` を生成

### 7.3 実機検証・テスト結果
* **検証環境**：`Mac14,2`（M2 MacBook Air 13.6" / macOS 27.3 / Apple Swift 6.4.4）
* **自動テスト**：`swift test` にて **3スイート / 23テスト全通過**（リングバッファ61件目破棄、9秒不発/10秒発火、300秒クールダウン、GPU 欠損・実測0・異常値、ヒンジ角度、温度フィルタ、Apple Silicon P/E コア計算、フォーマッタ等）
* **実機取得スパイク**：GPU・温度（35センサー）・環境光・画面輝度・ヒンジ角度・バッテリー・ディスク・ネットワーク・プロセス一覧・自アプリ負荷の実測取得を確認済み
* **Git / リモート**：`main` ブランチを初期化・コミット済み（https://github.com/goumei6666666/mac-resource-monitor2）

### 7.4 次の実装候補（未実装）
* **起動体験の仕上げ（§6.1）**：アプリアイコン作成、再クリック時のパネル表示、`/Applications` インストール対応
* **拡張機能（§3.2 より優先候補）**：
  * `F-3.2` ノッチ展開・収納アニメーション
  * `F-5.2〜5.4` RunCat 風アニメーション枠
  * `F-7.1 / 7.3 / 7.4` 省電力モード連動・非表示時の収集休止
  * `F-3.3` タブ切り替えダッシュボード / `F-3.4 / F-8.2` ローカル設定管理
* **完成後対応（§6.2）**：ログイン時自動起動（`SMAppService.mainApp`）
