import Foundation

/// Normalized login-item registration status mapped from `SMAppService.mainApp.status` (F-10.4).
/// Lives in `NotchMonitorCore` so `NotchMonitorUI` and unit tests remain independent of `ServiceManagement` (F-5.1).
public enum LaunchAtLoginStatus: String, Sendable, Equatable, Hashable {
    case enabled
    case notRegistered
    case requiresApproval
    case unavailable
}

/// User-facing informational/warning banner message displayed independently of metric threshold alerts.
public struct StatusNotice: Sendable, Equatable {
    public let title: String
    public let message: String
    public let showsLoginItemsShortcut: Bool

    public init(
        title: String,
        message: String,
        showsLoginItemsShortcut: Bool = false
    ) {
        self.title = title
        self.message = message
        self.showsLoginItemsShortcut = showsLoginItemsShortcut
    }
}

/// Result of toggling launch-at-login registration (F-10.4).
public struct LaunchAtLoginOutcome: Sendable, Equatable {
    public let status: LaunchAtLoginStatus
    public let isEnabled: Bool
    public let notice: StatusNotice?

    public init(
        status: LaunchAtLoginStatus,
        isEnabled: Bool,
        notice: StatusNotice? = nil
    ) {
        self.status = status
        self.isEnabled = isEnabled
        self.notice = notice
    }
}

/// Pure policy evaluating the outcome of enabling or disabling launch-at-login (F-10.4).
public enum LaunchAtLoginPolicy {
    public static func evaluate(
        targetEnabled: Bool,
        resultingStatus: LaunchAtLoginStatus,
        errorDescription: String? = nil
    ) -> LaunchAtLoginOutcome {
        if resultingStatus == .unavailable {
            return LaunchAtLoginOutcome(
                status: .unavailable,
                isEnabled: false,
                notice: StatusNotice(
                    title: "ログイン時自動起動は利用できません",
                    message: "自動起動の設定は .app バンドルとして起動している場合のみ利用できます。",
                    showsLoginItemsShortcut: false
                )
            )
        }

        if let errorDescription, !errorDescription.isEmpty {
            let actionText = targetEnabled ? "登録" : "解除"
            return LaunchAtLoginOutcome(
                status: resultingStatus,
                isEnabled: resultingStatus == .enabled,
                notice: StatusNotice(
                    title: "ログイン時自動起動の\(actionText)に失敗しました",
                    message: "システム設定 > 一般 > ログイン項目 を確認してください（\(errorDescription)）。",
                    showsLoginItemsShortcut: true
                )
            )
        }

        switch resultingStatus {
        case .enabled:
            return LaunchAtLoginOutcome(
                status: .enabled,
                isEnabled: true,
                notice: nil
            )
        case .requiresApproval:
            return LaunchAtLoginOutcome(
                status: .requiresApproval,
                isEnabled: false,
                notice: StatusNotice(
                    title: "ログイン項目の承認が必要です",
                    message: "システム設定 > 一般 > ログイン項目 で「Notch Monitor」のバックグラウンド実行を許可してください。",
                    showsLoginItemsShortcut: true
                )
            )
        case .notRegistered:
            if targetEnabled {
                return LaunchAtLoginOutcome(
                    status: .notRegistered,
                    isEnabled: false,
                    notice: StatusNotice(
                        title: "ログイン時自動起動が有効化されませんでした",
                        message: "システム設定 > 一般 > ログイン項目 の状態を確認してください。",
                        showsLoginItemsShortcut: true
                    )
                )
            }
            return LaunchAtLoginOutcome(
                status: .notRegistered,
                isEnabled: false,
                notice: nil
            )
        case .unavailable:
            return LaunchAtLoginOutcome(
                status: .unavailable,
                isEnabled: false,
                notice: nil
            )
        }
    }
}
