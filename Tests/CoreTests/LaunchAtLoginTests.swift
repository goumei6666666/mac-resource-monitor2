import Foundation
import Testing
@testable import NotchMonitorCore

@Suite("LaunchAtLogin Policy Tests")
struct LaunchAtLoginTests {
    @Test("Enabling launch at login succeeds cleanly when status becomes enabled")
    func testEnableSucceedsWhenEnabled() {
        let outcome = LaunchAtLoginPolicy.evaluate(
            targetEnabled: true,
            resultingStatus: .enabled
        )
        #expect(outcome.status == .enabled)
        #expect(outcome.isEnabled)
        #expect(outcome.notice == nil)
    }

    @Test("Disabling launch at login succeeds cleanly when status becomes notRegistered")
    func testDisableSucceedsWhenNotRegistered() {
        let outcome = LaunchAtLoginPolicy.evaluate(
            targetEnabled: false,
            resultingStatus: .notRegistered
        )
        #expect(outcome.status == .notRegistered)
        #expect(!outcome.isEnabled)
        #expect(outcome.notice == nil)
    }

    @Test("RequiresApproval surfaces System Settings Login Items guidance and keeps enabled false")
    func testRequiresApprovalSurfacesGuidance() {
        let outcome = LaunchAtLoginPolicy.evaluate(
            targetEnabled: true,
            resultingStatus: .requiresApproval
        )
        #expect(outcome.status == .requiresApproval)
        #expect(!outcome.isEnabled)
        #expect(outcome.notice != nil)
        #expect(outcome.notice?.showsLoginItemsShortcut == true)
        #expect(outcome.notice?.message.contains("ログイン項目") == true)
    }

    @Test("Error during register or unregister surfaces guidance and preserves actual status")
    func testErrorSurfacesGuidanceAndPreservesActualStatus() {
        let enableError = LaunchAtLoginPolicy.evaluate(
            targetEnabled: true,
            resultingStatus: .notRegistered,
            errorDescription: "Operation not permitted"
        )
        #expect(!enableError.isEnabled)
        #expect(enableError.notice?.title.contains("登録") == true)
        #expect(enableError.notice?.message.contains("Operation not permitted") == true)
        #expect(enableError.notice?.showsLoginItemsShortcut == true)

        let disableError = LaunchAtLoginPolicy.evaluate(
            targetEnabled: false,
            resultingStatus: .enabled,
            errorDescription: "Service busy"
        )
        #expect(disableError.isEnabled)
        #expect(disableError.notice?.title.contains("解除") == true)
        #expect(disableError.notice?.message.contains("Service busy") == true)
    }

    @Test("Unavailable status outside app bundle returns disabled with non-settings notice")
    func testUnavailableReturnsDisabledWithBundleNotice() {
        let outcome = LaunchAtLoginPolicy.evaluate(
            targetEnabled: true,
            resultingStatus: .unavailable
        )
        #expect(outcome.status == .unavailable)
        #expect(!outcome.isEnabled)
        #expect(outcome.notice != nil)
        #expect(outcome.notice?.showsLoginItemsShortcut == false)
    }

    @Test("Enabling that silently stays notRegistered surfaces verification guidance")
    func testEnableRemainingNotRegisteredSurfacesGuidance() {
        let outcome = LaunchAtLoginPolicy.evaluate(
            targetEnabled: true,
            resultingStatus: .notRegistered
        )
        #expect(!outcome.isEnabled)
        #expect(outcome.notice != nil)
        #expect(outcome.notice?.showsLoginItemsShortcut == true)
    }
}
