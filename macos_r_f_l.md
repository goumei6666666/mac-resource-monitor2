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
* **R-10：日常利用しやすい起動・配布・常駐体験**
  * `/Applications/NotchMonitor.app` として配置でき、Dock・Finder・Spotlight から迷わず起動・詳細パネル開閉ができ、完成後は必要に応じてログイン時自動起動を任意に ON/OFF できること。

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

### 3.1.5 次期実装機能（R・F・L 確定済み・実装待ち）

| 対応R | 機能ID | 機能名 | 概要 | ステータス |
| :--- | :--- | :--- | :--- | :--- |
| R-2 | **F-2.5** | 初回センサー自動検出・未対応非表示機能 | 初回起動時に全センサーを受動テストし、測定可否を `settings.json` へ保存。未対応センサーは収集スキップ＆画面非表示（手動再検出可）。 | L確定済み（実装待ち） |
| R-3 | **F-3.2** | ノッチ展開・収納アニメーション機能（3段階遷移） | 待機時（完全非表示［既定］／極細横バー／脈動ミニアイコン／アイコン＋横バーを選択可）→ ノッチホバーで左右展開（スライド＋フェード／フェードのみを選択可、離脱後0.4秒で収納）→ クリックで詳細パネル固定。 | L確定済み（実装待ち） |
| R-3 | **F-3.3** | 3タブ構成詳細パネル機能 | **Apple Native Glass** 調のすりガラスデザイン＋セグメント型 3 タブ（`概要` / `詳細・センサー` / `設定`）。タブ選択と `F-7.3` の重い収集休止を連動。 | L確定済み（実装待ち） |
| R-3 | **F-3.4** | 表示項目カスタマイズ機能 | ノッチ左右 4 枠の表示指標入替、および詳細パネル各ブロックの ON/OFF 切替（OFF 時は `F-7.2` 連動で収集も休止）を `settings.json` へ保存。 | L確定済み（実装待ち） |
| R-3 | **F-3.6** | 画面設定変更時のノッチ再配置機能 | `didChangeScreenParametersNotification` 受信時のみ `NotchLayout` を再計算し、ノッチ左右・詳細パネルの位置ズレを自動補正。 | L確定済み（実装待ち） |
| R-7 | **F-7.1** | 3段階ポーリング間隔設定機能 | 更新間隔を `3秒（高速）` / `5秒（標準・既定）` / `10秒（省電力）` の 3 段階で切替。アラートは経過時間ベース（最低2回連続かつ10秒以上）へ統一。 | L確定済み（実装待ち） |
| R-7 | **F-7.2** | モジュール単位 ON/OFF 機能 | `MonitorSettings` 経由で任意モジュールの収集 ON/OFF を制御する。 | L確定済み（実装待ち） |
| R-7 | **F-7.3** | 詳細パネル閉時の重い収集休止機能 | パネル閉時はコンパクト表示＋アラート用の軽量項目のみ収集し、プロセス上位・物理センサー等の重い収集を休止する。 | L確定済み（実装待ち） |
| R-7 | **F-7.4** | macOS 低電力モード連動機能 | `NSProcessInfoPowerStateDidChange` を検知し、低電力モード ON 時は自動で `10秒` 間隔へフォールバックする。 | L確定済み（実装待ち） |
| R-8 | **F-8.2** | ローカル設定管理機能 | `schemaVersion` 付き `MonitorSettings`（`Codable`）を `~/Library/Application Support/NotchMonitor/settings.json` へ原子保存する。 | L確定済み（実装待ち） |
| R-10 | **F-10.1** | カスタムアプリアイコン生成・埋め込み機能 | 案A（ノッチ＋左右ピル＋スパークライン）の `AppIcon.icns` をローカルスクリプトで生成し `.app` へ埋め込む。 | L確定済み（実装待ち） |
| R-10 | **F-10.2** | 再オープン時トグル表示機能 | 起動中に Dock / Finder / Spotlight から再度開いた際、二重起動せず詳細パネルを開閉トグルする。 | L確定済み（実装待ち） |
| R-10 | **F-10.3** | `/Applications` インストール機能 | `scripts/build-app.sh --install` 指定時のみ `/Applications/NotchMonitor.app` へ安全に配置する。 | L確定済み（実装待ち） |
| R-10 | **F-10.4** | ログイン時自動起動 ON/OFF 機能 | `SMAppService.mainApp` を用い、コンパクト表示の右クリックメニューから自動起動を任意に切替できる。 | L確定済み（完成後導入） |

### 3.2 将来拡張枠（保留／L 未定）

| 対応R | 機能ID | 機能名 | ステータス |
| :--- | :--- | :--- | :--- |
| R-5 | **F-5.2** | アニメーションスロット予約機能 | 将来拡張枠として温存（当面はグラフ系に注力・猫等UIは諦めず `F-5.1` 維持） |
| R-5 | **F-5.3** | 負荷連動パラメータ変換機能 | 将来拡張枠として温存 |
| R-5 | **F-5.4** | 物理センサー連動フック機能 | 将来拡張枠として温存 |
| R-5 | **F-5.5** | 外部テーマ／アセット読み込み準備 | 将来拡張枠として温存 |

### 3.3 見送り・除外

| 対応R | 機能ID | 機能名 | 理由・備考 |
| :--- | :--- | :--- | :--- |
| R-1 | **F-1.4** | 周辺機器バッテリー取得機能 | 不要のため見送り |
| R-2 | **F-2.4** | 簡易イベント検知機能 | 不要のため見送り |
| R-4 | **F-4.2〜4.4** | ローカルDB永続化・自動間引き・長期履歴グラフ | メモリ上60サンプル（3〜10分）で十分＆ディスク負荷回避のため除外 |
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

### 4.4.5 設計図一覧（R・F・L 対応マップ）
確定済みの R・F（`R-1〜R-10` / `F-1.1〜F-10.4`）に対する論理・構造設計（L）を、**1図1テーマ**の原則で 8 つの Mermaid 図（個別ファイル `01_...`〜`08_...` と同期）に整理している。

| No. | 設計図 | 対応 R | 対応 F | 図法 | 個別ファイル |
| :---: | :--- | :--- | :--- | :--- | :--- |
| 1 | モジュール構成・依存境界図（§4.5） | R-1〜R-8, R-10 | F-5.1, F-6.1, F-8.1, F-10.4 | `flowchart TB` | [`01_module_architecture.md`](01_module_architecture.md) |
| 2 | 1周期サンプリング処理フロー（§4.6） | R-1, R-2, R-4, R-6, R-7, R-8 | F-1.1〜1.3, F-1.5, F-2.1〜2.3, F-4.1, F-5.1, F-6.1, F-7.5, F-8.1 | `sequenceDiagram` | [`02_sampling_sequence.md`](02_sampling_sequence.md) |
| 3 | ドメインデータ構造図（§4.7） | R-1, R-2, R-7 | F-1.1〜1.3, F-2.1〜2.3, F-7.5 | `classDiagram` | [`03_domain_data_model.md`](03_domain_data_model.md) |
| 4 | 表示レンダラー分離構造図（§4.8） | R-3, R-5, R-10 | F-3.1, F-3.5, F-5.1, F-5.2〜5.5, F-10.4 | `classDiagram` | [`04_renderer_separation.md`](04_renderer_separation.md) |
| 5 | 画面の状態遷移図（§4.9） | R-3, R-10 | F-3.1, F-3.5, F-10.2 | `stateDiagram-v2` | [`05_ui_state_transition.md`](05_ui_state_transition.md) |
| 6 | しきい値アラート判定の状態遷移図（§4.10） | R-1 | F-1.5 | `stateDiagram-v2` | [`06_alert_state_transition.md`](06_alert_state_transition.md) |
| 7 | ビルド・アイコン生成・インストール処理フロー（§6.2） | R-8, R-10 | F-8.1, F-10.1, F-10.3 | `flowchart LR` | [`07_build_install_flow.md`](07_build_install_flow.md) |
| 8 | ログイン時自動起動切替シーケンス（§6.3） | R-5, R-10 | F-5.1, F-10.4 | `sequenceDiagram` | [`08_launch_at_login_sequence.md`](08_launch_at_login_sequence.md) |
| 9 | 動的ポーリング・収集プロファイル判定フロー（§6.5） | R-7, R-8 | F-7.1〜7.4, F-8.2 | `flowchart TD` | [`09_polling_profile_flow.md`](09_polling_profile_flow.md) |
| 10 | 初回センサー検出・設定永続化シーケンス（§6.6） | R-2, R-6, R-8 | F-2.5, F-6.1, F-8.2 | `sequenceDiagram` | [`10_sensor_probe_settings_sequence.md`](10_sensor_probe_settings_sequence.md) |
| 11 | ノッチ3段階ホバー展開の状態遷移図（§6.8） | R-3, R-8, R-10 | F-3.1, F-3.2, F-3.5, F-8.2, F-10.2 | `stateDiagram-v2` | [`11_notch_hover_state_transition.md`](11_notch_hover_state_transition.md) |
| 12 | 詳細パネル3タブ構成・表示カスタマイズ連動図（§6.10） | R-3, R-7, R-8 | F-3.3, F-3.4, F-7.2, F-7.3, F-8.2 | `flowchart LR` | [`12_detail_tabs_customization_flow.md`](12_detail_tabs_customization_flow.md) |

### 4.5 モジュール構成・依存境界図（静的構成）
* **対応 R / F**：`R-1〜R-8, R-10` / `F-5.1`（UI分離）, `F-6.1`（Read-Only）, `F-8.1`（外部通信ゼロ）, `F-10.4`（ログイン項目管理）
* **テーマ**：SwiftPM の 4 ターゲット構成と macOS 外部境界における依存制約（`F-5.1` UI分離・`F-6.1` Read-Only・`F-8.1` 外部通信ゼロ）
* **図法の選定理由**：レイヤー間の依存方向と外部サブシステムとの境界（外部ネットワークを持たないこと、UI が OS API に依存しないこと）を俯瞰するため、C4 コンテナ図に相当する `flowchart TB` を選定。
* **個別ファイル**：[`01_module_architecture.md`](01_module_architecture.md)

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

### 4.6 1周期サンプリング処理フロー（時系列）
* **対応 R / F**：`R-1, R-2, R-4, R-6, R-7, R-8` / `F-1.1〜1.3, F-1.5, F-2.1〜2.3, F-4.1, F-5.1, F-6.1, F-7.5, F-8.1`
* **テーマ**：1.0 秒周期の収集・履歴蓄積・しきい値判定・ローカル通知・UI 描画までの処理順序
* **図法の選定理由**：バックグラウンド収集からメインスレッドでの状態更新・通知・描画までの時系列と受け渡しデータを明確にするため、`sequenceDiagram` を選定。
* **個別ファイル**：[`02_sampling_sequence.md`](02_sampling_sequence.md)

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

### 4.7 ドメインデータ構造図（スナップショットモデル）
* **対応 R / F**：`R-1, R-2, R-7` / `F-1.1〜1.3, F-2.1〜2.3, F-7.5`
* **テーマ**：`NotchMonitorCore` が保持する監視データモデル（値型）の構成と包含関係
* **図法の選定理由**：`SystemSnapshot` を頂点とする値型モデルの包含関係および欠損を表す Optional フィールドを正確に共有するため、`classDiagram` を選定。
* **個別ファイル**：[`03_domain_data_model.md`](03_domain_data_model.md)

```mermaid
classDiagram
    class SystemSnapshot {
        +Date timestamp
        +ResourceMetrics resources
        +Array~ProcessEntry~ topCpuProcesses
        +Array~ProcessEntry~ topMemProcesses
        +SensorMetrics sensors
        +SelfMetrics selfLoad
    }

    class ResourceMetrics {
        +Double cpuTotal
        +Double cpuUser
        +Double cpuSystem
        +Array~Double~ cpuCores
        +Int performanceCoreCount
        +Double? gpuUsage
        +Double memoryUsedRatio
        +MemoryPressure memoryPressure
        +Double swapUsedBytes
        +Double diskReadBps
        +Double diskWriteBps
        +Double? diskUsedBytes
        +Double? diskTotalBytes
        +Double netInBps
        +Double netOutBps
        +String? networkInterface
        +TimeInterval? uptimeSeconds
        +Double? temperatureMax
        +Double? batteryPercent
        +Bool isCharging
    }

    class MemoryPressure {
        <<enumeration>>
        normal
        warning
        critical
    }

    class ProcessEntry {
        +Int32 pid
        +String name
        +Double cpuPercent
        +Double memoryBytes
    }

    class SensorMetrics {
        +Vector3? accelerometer
        +Vector3? gyroscope
        +Double? ambientLightLux
        +Double? screenBrightness
        +Double? hingeAngleDeg
    }

    class Vector3 {
        +Double x
        +Double y
        +Double z
    }

    class SelfMetrics {
        +Double cpuPercent
        +Double memoryBytes
    }

    SystemSnapshot "1" *-- "1" ResourceMetrics : リソース指標を保持
    SystemSnapshot "1" *-- "0..10" ProcessEntry : CPU上位5件・MEM上位5件を保持
    SystemSnapshot "1" *-- "1" SensorMetrics : 物理・環境センサー値を保持
    SystemSnapshot "1" *-- "1" SelfMetrics : 自アプリ負荷を保持
    ResourceMetrics "1" --> "1" MemoryPressure : メモリ圧迫度を参照
    SensorMetrics "1" *-- "0..2" Vector3 : 加速度・ジャイロ3軸値を保持
```

### 4.8 表示レンダラー分離構造図（UI 差し替え境界）
* **対応 R / F**：`R-3, R-5, R-10` / `F-3.1, F-3.5, F-5.1, F-5.2〜5.5, F-10.4`
* **テーマ**：`F-5.1` 描画インターフェース分離と、将来のアニメーション表現（`F-5.2〜5.5`）の拡張ポイント
* **図法の選定理由**：`MonitorRenderer` プロトコルに対する具象ストアと SwiftUI ビューの役割分担、および将来の差し替え可能性を示すため、`classDiagram` を選定。
* **個別ファイル**：[`04_renderer_separation.md`](04_renderer_separation.md)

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

### 4.9 画面の状態遷移図（MVP ＋ 再オープントグル）
* **対応 R / F**：`R-3, R-10` / `F-3.1, F-3.5, F-10.2`
* **テーマ**：ユーザー操作（クリック・再オープン・固定解除・終了）と画面表示状態の遷移
* **図法の選定理由**：クリック・アプリアイコン再クリック・固定解除・終了といったイベントに対する画面状態の切り替わりを漏れなく表現するため、`stateDiagram-v2` を選定。
* **個別ファイル**：[`05_ui_state_transition.md`](05_ui_state_transition.md)

```mermaid
stateDiagram-v2
    state "コンパクト表示 (F-3.1: ノッチ左右常時表示)" as CompactVisible
    state "ピン留め詳細表示 (F-3.5: ノッチ直下パネル固定)" as PinnedOpen

    [*] --> CompactVisible : アプリ起動 (NSPanel 初期化)
    CompactVisible --> PinnedOpen : ノッチ左右クリック / 右クリックメニュー / アプリアイコン再クリック (F-10.2)
    PinnedOpen --> CompactVisible : 固定解除クリック / ノッチ左右再クリック / アプリアイコン再クリック (F-10.2)
    CompactVisible --> [*] : 右クリックメニューで終了を選択
    PinnedOpen --> [*] : 電源ボタン / 右クリックメニューで終了を選択
```

* *※待機時非表示・ホバー展開の3段階遷移（`F-3.2`）、タブ切替（`F-3.3`）、RunCat風アニメーション（`F-5.2`）は将来拡張枠のため MVP の状態遷移からは分離。*

### 4.10 しきい値アラート判定の状態遷移図（種別単位）
* **対応 R / F**：`R-1` / `F-1.5`
* **テーマ**：`AlertEvaluator`（`F-1.5`）における単一アラート種別の連続超過カウントと 300 秒クールダウン制御
* **図法の選定理由**：10 秒連続超過（CPU・温度）や即時発火（メモリ・バッテリー）、欠損値リセット、300 秒間の再通知抑止といった状態依存ルールを明確にするため、`stateDiagram-v2` を選定。
* **個別ファイル**：[`06_alert_state_transition.md`](06_alert_state_transition.md)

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

## 6. 起動・配布・常駐仕様（R・F・L 確定版：`F-10.1〜F-10.4`）

### 6.1 確定仕様（Logic / Layout / Tech）

#### ① カスタムアプリアイコン（`F-10.1`）
* **デザイン仕様（案A：ノッチ＋左右ピル＋スパークライン）**：
  * ベース背景：現行ダークUI（`PinnedPanelView`）と揃えたダークチャコール基調（`#14171C` 系）の角丸キャンバス。
  * 上部中央：M2 MacBook Air のノッチシルエット。
  * ノッチ左右：コンパクト表示（`F-3.1`）を象徴するシアン／ブルー系のミニピル。
  * 中央下部：リアルタイム監視を象徴するシアン系のスパークライン波形。
* **生成・埋め込み方式（外部依存・外部通信ゼロ）**：
  * `scripts/generate-icon.swift`（macOS 標準の `CoreGraphics` / `ImageIO` のみ使用）で `16x16`〜`512x512`（`@1x` / `@2x`）の PNG 群を `AppIcon.iconset` として一時生成する。
  * macOS 標準コマンド `iconutil -c icns` で `AppIcon.icns` に変換し、`dist/NotchMonitor.app/Contents/Resources/AppIcon.icns` へ配置、`Info.plist` に `CFBundleIconFile = AppIcon` を設定する。

#### ② 起動中再オープン時のトグル表示（`F-10.2`）
* **制御方式**：`AppDelegate` に `applicationShouldHandleReopen(_:hasVisibleWindows:)` を実装する。
* **挙動（トグル動作）**：
  * 起動中に Dock / Finder / Spotlight から `NotchMonitor.app` を再度開いた場合、`togglePinnedPanel()` を呼び出す（詳細パネルが閉じていれば開き、開いていれば閉じる）。
  * 戻り値として `false` を返し、不要な空ウィンドウ生成や二重起動を防止する。

#### ③ `/Applications` インストール方式（`F-10.3`）
* **CLI 仕様**：`./scripts/build-app.sh [release|debug] [--install]`（既定は `release`、`--install` なし）。
* **挙動ルール**：
  * `--install` 未指定時：`dist/NotchMonitor.app` のみビルド・署名し、日常利用中の `/Applications/NotchMonitor.app` には一切触れない。
  * `--install` 指定時：ビルド・アイコン埋め込み・アドホック署名後に `/Applications/NotchMonitor.app` へ上書き配置する。既存の `NotchMonitor` が起動中の場合は、再起動が必要である旨を標準出力へ案内する。

#### ④ ログイン時自動起動 ON/OFF（`F-10.4` ※完成後導入）
* **導入タイミング**：アプリ完成後に有効化（開発中はデフォルト OFF）。
* **UI 配置**：コンパクト表示（`NotchCompactView`）の右クリックメニューに、チェック状態付きの「ログイン時に自動起動」項目を追加する。
* **UI 分離（`F-5.1`）の維持**：
  * `NotchMonitor`（App 層）に `LaunchAtLoginController` を置き、`ServiceManagement`（`SMAppService.mainApp`）の呼び出しを閉じ込める。
  * `NotchMonitorUI`（`NotchCompactView`）へは `isLaunchAtLoginEnabled: Bool`・`isLaunchAtLoginAvailable: Bool`（`.app` バンドル実行時のみ有効）および `onToggleLaunchAtLogin: () -> Void` コールバックのみを渡す。
* **状態・エラー処理**：
  * `SMAppService.mainApp.status == .enabled` でチェック ON、それ以外は OFF。
  * `.requiresApproval` または登録／解除失敗時は、パネル内アラートまたは通知で「システム設定 > 一般 > ログイン項目」の確認を促す。

### 6.2 ビルド・アイコン生成・インストール処理フロー（`F-10.1` / `F-10.3`）
* **対応 R / F**：`R-8, R-10` / `F-8.1, F-10.1, F-10.3`
* **テーマ**：`scripts/build-app.sh` におけるビルド・アイコン埋め込み・任意 `/Applications` 配置の処理分岐
* **図法の選定理由**：オプション有無による出力先の分岐とビルド成果物の受け渡しを明快にするため、`flowchart LR` を選定。
* **個別ファイル**：[`07_build_install_flow.md`](07_build_install_flow.md)

```mermaid
flowchart LR
    Start["ビルド開始 (scripts/build-app.sh)"] -->|"構成引数 (release / debug)"| SwiftBuild["swift build (バイナリ生成)"]
    Start -->|"アイコン生成要求"| IconGen["generate-icon.swift (iconset生成)"]
    IconGen -->|"AppIcon.iconset (各解像度PNG)"| IconUtil["iconutil (icns変換)"]
    SwiftBuild -->|"実行バイナリ (NotchMonitor)"| Bundle["dist/NotchMonitor.app 組み立て"]
    IconUtil -->|"AppIcon.icns"| Bundle
    Bundle -->|"Info.plist + Resources + バイナリ"| Sign["codesign (アドホック署名)"]
    Sign -->|"署名済み .app バンドル"| CheckInstall{"--install 指定あり?"}
    CheckInstall -->|"いいえ (開発ビルド完了)"| DoneDist["dist/NotchMonitor.app のみ更新"]
    CheckInstall -->|"はい (配布配置)"| CopyApps["/Applications/NotchMonitor.app へ上書き配置"]
```

### 6.3 ログイン時自動起動切替シーケンス（`F-10.4`）
* **対応 R / F**：`R-5, R-10` / `F-5.1, F-10.4`
* **テーマ**：右クリックメニュー操作から `SMAppService.mainApp` 反映・UI チェック状態更新までの境界分離フロー
* **図法の選定理由**：`NotchMonitorUI` が `ServiceManagement` に直接依存しない境界（`F-5.1`）と、要承認・失敗時の分岐を時系列で確認するため、`sequenceDiagram` を選定。
* **個別ファイル**：[`08_launch_at_login_sequence.md`](08_launch_at_login_sequence.md)

```mermaid
sequenceDiagram
    autonumber
    participant User as ユーザー
    participant View as NotchCompactView (UI層)
    participant Delegate as AppDelegate (App層)
    participant LoginCtrl as LaunchAtLoginController (App層)
    participant SM as SMAppService.mainApp (macOS)

    User->>View: 右クリックメニュー「ログイン時に自動起動」を選択
    View->>Delegate: トグル操作イベント (onToggleLaunchAtLogin)
    Delegate->>LoginCtrl: 登録状態の切替依頼 (目標 ON / OFF)
    LoginCtrl->>SM: register() または unregister() 実行
    SM-->>LoginCtrl: 更新後ステータス (enabled / notRegistered / requiresApproval / error)
    LoginCtrl-->>Delegate: 反映結果 (有効フラグ + 要承認/エラー情報)
    Delegate->>View: 表示状態更新 (isLaunchAtLoginEnabled)

    opt 要承認 (requiresApproval) または失敗時
        Delegate->>User: システム設定「ログイン項目」確認の案内を表示
    end
```

### 6.4 非UI基盤の確定 L 仕様（`F-2.5` / `F-3.6` / `F-7.1〜7.4` / `F-8.2`）

#### ① 3段階ポーリング・休止・低電力モード連動（`F-7.1〜F-7.4`）
* **更新間隔の 3 段階（`F-7.1`）**：
  * `fast`：**3 秒**（高速）
  * `standard`：**5 秒**（標準・デフォルト）
  * `eco`：**10 秒**（省電力）
* **パネル閉時・タブ連動の重い収集休止（`F-7.3`）**：
  * 詳細パネルが閉じている間、または `概要` / `設定` タブ表示中は、プロセス上位（`libproc`）・物理/環境センサーの重い収集を休止し、`詳細・センサー` タブを表示している間のみこれらを収集する（パネル閉時はコンパクト表示＋アラート判定用の最小項目のみ収集）。
* **macOS 低電力モード連動（`F-7.4`）**：
  * `NotificationCenter` で `NSProcessInfoPowerStateDidChange` を購読し、`ProcessInfo.processInfo.isLowPowerModeEnabled == true` の間は実効更新間隔を自動で **10 秒** へフォールバックする（解除時はユーザー設定値へ自動復帰）。
* **既存ロジックとの整合**：
  * **`AlertEvaluator`（`F-1.5`）**：回数ベース（10回連続）から **「最低 2 サンプル連続 かつ 超過開始時刻からの経過時間 ≥ 10.0 秒」** へ変更し、`3s / 5s / 10s` いずれの間隔でも単発スパイク誤報を防ぎつつ 10 秒連続判定を維持する。
  * **`SnapshotBuffer`（`F-4.1`）**：直近 **60 サンプル保持** のまま維持し、設定間隔に応じて **直近 3 分（3s）／5 分（5s）／10 分（10s）** の推移を保持する。

#### ② ローカル設定管理（`F-8.2`）
* **データ構造**：`NotchMonitorCore` に `MonitorSettings: Codable, Sendable, Equatable` を定義する。
  * 主な項目：`schemaVersion`（マイグレーション用）、`pollingInterval`（`3s / 5s / 10s`、既定 `5s`）、`enabledModules`（`F-7.2 / F-3.4` ブロック表示＆収集 ON/OFF）、`compactLeftMetrics` / `compactRightMetrics`（`F-3.4` ノッチ左右各 2 枠の表示指標）、`sensorAvailability`（`F-2.5` 初回診断結果）、`idleAppearance`（`F-3.2` 待機見た目：`hidden`［既定］ / `minimalBar` / `minimalIcon` / `minimalHybrid`）、`expandAnimation`（`F-3.2` 展開アニメ：`slideAndFade`［既定］ / `fadeOnly`）。
* **保存方式**：`~/Library/Application Support/NotchMonitor/settings.json` へ原子的（`.atomic`）に JSON 書き込みする。破損・未作成時は安全にデフォルト値へフォールバックする。

#### ③ 初回センサー自動検出・未対応センサーの非表示＆収集スキップ（`F-2.5`）
* **初回起動時プローブ**：`settings.json` に `sensorAvailability` が未記録の場合のみ、全センサー（環境光・画面輝度・ヒンジ角度・受動加速度・受動ジャイロ）を 1 回だけ Read-Only 受動プローブし、測定可否マップを `settings.json` へ保存する。
* **通常稼働時の振る舞い**：
  * 測定不可と判定されたセンサー（例：Read-Only で未配信の加速度・ジャイロ）は通常収集ループからスキップして負荷を削減し、UI 側にも表示しない（常に `N/A` の行を並べない）。
  * 測定可能と判定されたセンサーのみ収集・表示する（一時的な単発欠損時のみ `--` / `N/A` 表示）。
* **手動再検出**：macOS アップデート後などに再確認したい場合は、手動トリガーで初回プローブを再実行して `settings.json` を更新できる。

#### ④ 画面設定変更時のノッチ位置自動再配置（`F-3.6`）
* **制御方式**：`AppDelegate` で `NSApplication.didChangeScreenParametersNotification` を購読する。
* **挙動**：ディスプレイ解像度・スケーリング変更通知を受け取ったタイミングでのみ `NotchLayout.current()` を再計算し、`compactPanel` および表示中の `pinnedPanel` のフレームを更新する（普段の定期負荷はゼロ）。

### 6.5 動的ポーリング・収集プロファイル判定フロー（`F-7.1〜7.4` / `F-8.2`）
* **対応 R / F**：`R-7, R-8` / `F-7.1, F-7.2, F-7.3, F-7.4, F-8.2`
* **テーマ**：ユーザー設定・低電力モード・パネル開閉・センサー可否から、実効更新間隔と収集対象を決定する判定ロジック
* **図法の選定理由**：複数の状態条件（低電力モード・パネル開閉・初回診断結果）による分岐と最終プロファイルの決定手順を明確にするため、`flowchart TD` を選定。
* **個別ファイル**：[`09_polling_profile_flow.md`](09_polling_profile_flow.md)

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

### 6.6 初回センサー検出・設定永続化シーケンス（`F-2.5` / `F-8.2`）
* **対応 R / F**：`R-2, R-6, R-8` / `F-2.5, F-6.1, F-8.2`
* **テーマ**：初回起動時の受動センサー診断・`settings.json` 保存・2回目以降の収集スキップおよびUI非表示の流れ
* **図法の選定理由**：起動時の初回プローブ有無による分岐と、`NotchMonitorUI` へ「測定可能なセンサー項目のみ」を渡す境界を時系列で示すため、`sequenceDiagram` を選定。
* **個別ファイル**：[`10_sensor_probe_settings_sequence.md`](10_sensor_probe_settings_sequence.md)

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

### 6.7 ノッチ展開・収納アニメーション（3段階遷移）の確定 L 仕様（`F-3.2`）
* **ビジュアル基盤**：**Apple Native Glass**（macOS 標準のダークすりガラス質感＋繊細な白境界線＋丸みのあるカプセル形状＋システムカラーアクセント）。
* **3つの表示状態**：
  1. **待機状態（`idle`）**：
     * 見た目モードは `MonitorSettings.idleAppearance`（`settings.json`）で 4 パターンから選択可能：
       * **`hidden`（完全非表示・デフォルト）** — 左右ウイングを完全透過にし、メニューバーをすっきり保つ。
       * **`minimalBar`（極細横バー）** — ノッチ左右に CPU / MEM 割合を示す極細横ゲージを表示（負荷に応じてシアン／ブルー → オレンジ → 赤）。
       * **`minimalIcon`（脈動ミニアイコン）** — ノッチ左右に極小アイコンを表示し、負荷が高いほど脈打つテンポと色を変化させる（将来の RunCat 枠 `F-5.2` とも親和性の高い表現）。
       * **`minimalHybrid`（アイコン＋極細横バー）** — ミニアイコンと極細横ゲージをスリムなカプセルに並べて表示。
     * いずれの待機モードでも `compactPanel.ignoresMouseEvents = true` として完全クリック透過にし、背後のメニューバー操作を妨げない。
  2. **ホバー展開状態（`hoverExpanded`）**：
     * ノッチ周辺の検知領域へマウスカーソルが入った瞬間、左右に `[CPU % | 温度]`・`[MEM % | バッテリー %]` を表示し、`compactPanel.ignoresMouseEvents = false` にしてクリック／右クリックを受け付ける。
     * 展開・収納アニメーションは `MonitorSettings.expandAnimation`（`settings.json`）で選択可能：
       * **`slideAndFade`（デフォルト）**：ノッチ内側から左右へスライドしながらフェード（約 `0.20s`）。
       * **`fadeOnly`**：その場でシンプルにフェードイン／アウト（約 `0.15s`）。
     * カーソルが検知領域（ノッチ＋左右ウイング）から外れた場合、**約 `0.40s` の猶予タイマー** を開始し、猶予内に戻ればキャンセル、経過すれば `idle` へ収納して再びクリック透過に戻す。
  3. **詳細パネル固定状態（`pinnedOpen`）**：
     * 展開中の左右エリアクリック（または `F-10.2` アプリアイコン再クリック）で詳細パネルを開閉トグル。
     * 固定中は `0.40s` 収納タイマーを無効化し、カーソルを外しても左右数値・詳細パネルともに維持する。固定解除時はカーソル位置に応じて `hoverExpanded` または `idle` へ戻る。
* **OS 検知方式（権限不要・UI 分離 `F-5.1` 維持）**：
  * `AppDelegate`（App 層）で `NSEvent.addGlobalMonitorForEvents(matching: .mouseMoved)` および `addLocalMonitorForEvents(matching: .mouseMoved)` を用いて `NSEvent.mouseLocation` を監視（アクセシビリティ権限不要・Read-Only）。
  * `NotchMonitorUI`（`NotchCompactRenderer`）へは状態値（`displayPhase`・`idleAppearance`・`expandAnimation`）のみを渡し、AppKit / `NSEvent` への依存を持ち込まない。

### 6.8 ノッチ3段階ホバー展開の状態遷移図（`F-3.2`）
* **対応 R / F**：`R-3, R-8, R-10` / `F-3.1, F-3.2, F-3.5, F-8.2, F-10.2`
* **テーマ**：待機（透過／極小サイン）→ ホバー展開 → クリック固定の 3 段階遷移と 0.4 秒収納猶予・クリック透過制御
* **図法の選定理由**：マウス侵入・離脱猶予・クリック固定・固定解除という複合イベントに対する状態遷移とクリック透過の切替条件を明確にするため、`stateDiagram-v2` を選定。
* **個別ファイル**：[`11_notch_hover_state_transition.md`](11_notch_hover_state_transition.md)

```mermaid
stateDiagram-v2
    state "待機状態 (idle: 完全非表示 or 極小バー/アイコン / クリック透過)" as Idle
    state "ホバー展開 (hoverExpanded: 左右数値表示 / クリック有効)" as Hover
    state "収納猶予中 (0.4秒タイマー待機 / クリック有効)" as Grace
    state "詳細パネル固定 (pinnedOpen: 左右数値 + 詳細パネル固定)" as Pinned

    [*] --> Idle : アプリ起動 (MonitorSettings 反映)
    Idle --> Hover : ノッチ周辺領域へマウス侵入 (選択アニメで展開)
    Idle --> Pinned : アプリアイコン再クリック (F-10.2)
    Hover --> Grace : ノッチ・ウイング領域からマウス離脱 (0.4秒タイマー開始)
    Grace --> Hover : 0.4秒以内に領域へマウス復帰 (タイマーキャンセル)
    Grace --> Idle : 0.4秒経過 (収納アニメ後にクリック透過へ復帰)
    Hover --> Pinned : 左右エリアクリック / 右クリックメニュー / アプリアイコン再クリック
    Grace --> Pinned : 左右エリアクリック / アプリアイコン再クリック
    Pinned --> Hover : 固定解除 / 再クリック (カーソルが領域内)
    Pinned --> Idle : 固定解除 / 再クリック (カーソルが領域外)
    Hover --> [*] : 右クリックメニューで終了を選択
    Pinned --> [*] : 電源ボタン / 右クリックメニューで終了を選択
```

### 6.9 詳細パネル3タブ構成・ビジュアルデザイン・表示カスタマイズ仕様（`F-3.3` / `F-3.4`）
* **ビジュアルデザイン（確定：Apple Native Glass）**：
  * **パネル質感**：macOS 標準のダークすりガラス背景（`NSVisualEffectView` / `.ultraThinMaterial` 系）＋繊細な白 1pt 枠線＋角丸 `18pt` のフローティングカード。
  * **タブバー**：Apple 標準の **セグメンテッド・ピル型**（半透明トラック上に選択中タブを明るい角丸ピルで強調）。
  * **カード＆カラー**：内部ブロックは淡い半透明サブカード（角丸 `12pt`）、アクセントは macOS システムカラー（CPU＝シアン、MEM＝ブルー、GPU＝ミント、警告＝オレンジ、危険＝レッド）＋等幅数字（`monospacedDigit()`）。
* **3タブ構成（`F-3.3`）**：
  * **`概要` タブ**：有効化された内部リソース（CPU / P・E コア / 温度 / GPU / MEM / Disk / Net / Batt / Uptime）および 60 サンプル推移グラフ（3分 / 5分 / 10分）。
  * **`詳細・センサー` タブ**：上位 5 プロセス（CPU / MEM）および初回診断（`F-2.5`）で測定可能と判定された物理・環境センサー（環境光・画面輝度・ヒンジ角度グラフィック等）。
  * **`設定` タブ**：更新間隔（`3秒 / 5秒 / 10秒`）、待機モード（`完全非表示` / `極細横バー` / `ミニアイコン動き` / `アイコン＋横バー`）、展開アニメ（`スライド＋フェード` / `フェードのみ`）、ノッチ左右表示項目の選択、詳細パネル各ブロックの ON/OFF、センサー再検出ボタン。
* **表示項目カスタマイズ（`F-3.4`）**：
  * **ノッチ左右 4 枠（左 2 枠・右 2 枠）**：`CompactMetricKind`（`cpuPercent` / `temperature` / `memoryPercent` / `batteryPercent` / `gpuPercent` / `netThroughput` / `diskThroughput`）から任意に割り当て可能（既定：左 `CPU%・温度`、右 `MEM%・バッテリー%`）。
  * **詳細パネル各ブロックの ON/OFF**：`MonitorSettings.enabledModules`（GPU / Disk / Net / 履歴グラフ / プロセス / センサー等）で切り替え可能。OFF にした項目は UI から非表示になり、同時に `F-7.2` 連動で該当コレクタの収集も休止する（ただししきい値アラート `F-1.5` の判定対象である CPU・メモリ・温度・バッテリーは安全のため収集維持）。
  * 変更はすべて即座に `settings.json`（`F-8.2`）へ原子保存され、UI 分離（`F-5.1`）を維持したままレンダラーおよび収集プロファイルへ反映される。

### 6.10 詳細パネル3タブ構成・表示カスタマイズ連動図（`F-3.3` / `F-3.4`）
* **対応 R / F**：`R-3, R-7, R-8` / `F-3.3, F-3.4, F-7.2, F-7.3, F-8.2`
* **テーマ**：`設定` タブでの表示項目変更とアクティブタブ切替が、`settings.json`・収集プロファイル・UI 描画へ波及する流れ
* **図法の選定理由**：UI 操作（設定変更・タブ選択）が設定保存・収集対象最適化・描画更新へどう連動するかを俯瞰するため、`flowchart LR` を選定。
* **個別ファイル**：[`12_detail_tabs_customization_flow.md`](12_detail_tabs_customization_flow.md)

```mermaid
flowchart LR
    SettingsTab["設定タブ操作 (F-3.3 / F-3.4)"] -->|"左右4枠選択・ブロックON/OFF変更"| SettingsStore["SettingsStore (settings.json 原子保存: F-8.2)"]
    SettingsStore -->|"更新済み MonitorSettings"| AppCtrl["AppDelegate (設定・タブ状態統括)"]
    TabSwitch["タブ切替操作 (概要 / 詳細・センサー / 設定)"] -->|"選択中タブID"| AppCtrl

    AppCtrl -->|"有効モジュール + 選択タブに応じた収集プロファイル (F-7.2 / F-7.3)"| Worker["SnapshotWorker / Collectors (不要収集を休止)"]
    AppCtrl -->|"左右4枠割り当て + 待機/アニメ設定"| CompactUI["NotchCompactRenderer (ノッチ左右表示)"]
    AppCtrl -->|"選択中タブ + 表示ブロック設定 + 測定可能センサー"| PinnedUI["PinnedPanelRenderer (3タブ詳細パネル)"]
```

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
* **`NotchMonitorCollectors`** (`Sources/Collectors/`): 全10種の Read-Only 収集モジュール、`IOHIDEventBridge`、`SystemSnapshotCollector`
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
* **起動・配布体験（§6.1〜6.3 / R・F・L 確定済み）**：`F-10.1` カスタムアプリアイコン（案A・ローカルスクリプト生成）、`F-10.2` 再オープン時トグル表示、`F-10.3` `build-app.sh --install` 対応
* **非UI基盤・省電力・安定性（§6.4〜6.6 / R・F・L 確定済み）**：
  * `F-8.2` ローカル設定管理（`MonitorSettings` + `settings.json` 原子保存）
  * `F-7.1〜7.4` 3段階更新間隔（`3s / 5s(既定) / 10s`）・パネル閉時休止・低電力モード自動10秒化・`AlertEvaluator` 経過時間ベース化
  * `F-2.5` 初回センサー検出・未対応センサーの収集スキップ＆非表示（手動再検出可）
  * `F-3.6` 画面設定変更時のノッチ再配置（`didChangeScreenParametersNotification`）
* **ノッチ・詳細パネル UI（§6.7〜6.10 / R・F・L・デザイン確定済み）**：
  * `F-3.2` 3段階遷移（Apple Native Glass、待機 4 モード［完全非表示(既定) / 極細横バー / 脈動ミニアイコン / アイコン＋横バー］選択、展開アニメ選択、0.4秒収納猶予、クリック透過制御）
  * `F-3.3` 3タブ構成詳細パネル（Apple Native Glass ＋ セグメント型 3 タブ：`概要` / `詳細・センサー` / `設定`・タブ連動休止）
  * `F-3.4` 表示項目カスタマイズ（ノッチ左右 4 枠入替 ＋ 詳細パネル各ブロック ON/OFF・`F-7.2` 収集休止連動）
* **完成後対応（§6.1 / R・F・L 確定済み）**：`F-10.4` ログイン時自動起動 ON/OFF（`SMAppService.mainApp`・右クリックメニュー）
* **将来拡張枠（§3.2 / L 未定・温存）**：
  * `F-5.2〜5.5` RunCat 風アニメーション枠（当面はグラフ系に注力、猫等UIは将来拡張として温存）
