# ビルド・アイコン生成・インストール処理フロー（`F-10.1` / `F-10.3`）

- **対応 R / F**：`R-8, R-10` / `F-8.1, F-10.1, F-10.3`
- **テーマ**：`scripts/build-app.sh` におけるビルド・アイコン埋め込み・任意 `/Applications` 配置の処理分岐
- **図法の選定理由**：オプション有無による出力先の分岐とビルド成果物の受け渡しを明快にするため、`flowchart LR` を選定。
- **粒度**：ビルドスクリプト工程／生成成果物単位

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
