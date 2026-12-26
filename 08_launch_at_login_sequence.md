# ログイン時自動起動切替シーケンス（`F-10.4`）

- **対応 R / F**：`R-5, R-10` / `F-5.1, F-10.4`
- **テーマ**：右クリックメニュー操作から `SMAppService.mainApp` 反映・UI チェック状態更新までの境界分離フロー
- **図法の選定理由**：`NotchMonitorUI` が `ServiceManagement` に直接依存しない境界（`F-5.1`）と、要承認・失敗時の分岐を時系列で確認するため、`sequenceDiagram` を選定。
- **粒度**：UI / App / macOS ServiceManagement の主要コンポーネント単位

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
