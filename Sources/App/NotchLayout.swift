import AppKit

/// Computes notch-aligned panel geometry and hover hit-test regions for a single M2 MacBook Air display
/// (no multi-display R-9 scope; updates on screen parameter changes per F-3.6).
struct NotchLayout {
    static let defaultNotchWidth: CGFloat = 188
    static let defaultBarHeight: CGFloat = 32
    static let wingWidth: CGFloat = 158
    static let pinnedTopGap: CGFloat = 8

    let notchWidth: CGFloat
    let barHeight: CGFloat
    let compactPanelFrame: NSRect
    let notchMidX: CGFloat
    let notchMinY: CGFloat

    /// Region around the physical notch that triggers hover expansion from the idle state (F-3.2).
    var notchHoverTriggerRect: NSRect {
        let triggerWidth = notchWidth + 64
        return NSRect(
            x: round(notchMidX - triggerWidth / 2.0),
            y: round(notchMinY - 4),
            width: round(triggerWidth),
            height: round(barHeight + 8)
        )
    }

    /// Region covering the notch and both expanded wings that keeps the hover state active (F-3.2).
    var expandedHoverRect: NSRect {
        compactPanelFrame.insetBy(dx: -8, dy: -6)
    }

    @MainActor
    static func current() -> NotchLayout {
        guard let screen = NSScreen.main ?? NSScreen.screens.first else {
            let totalWidth = wingWidth * 2 + defaultNotchWidth
            return NotchLayout(
                notchWidth: defaultNotchWidth,
                barHeight: defaultBarHeight,
                compactPanelFrame: NSRect(x: 0, y: 0, width: totalWidth, height: defaultBarHeight),
                notchMidX: totalWidth / 2,
                notchMinY: 0
            )
        }

        let screenFrame = screen.frame
        let topInset = screen.safeAreaInsets.top
        let barHeight = topInset > 0 ? topInset : max(NSStatusBar.system.thickness, defaultBarHeight)

        let notchWidth: CGFloat
        let notchMidX: CGFloat

        if let leftArea = screen.auxiliaryTopLeftArea,
           let rightArea = screen.auxiliaryTopRightArea,
           rightArea.minX > leftArea.maxX {
            notchWidth = rightArea.minX - leftArea.maxX
            notchMidX = (leftArea.maxX + rightArea.minX) / 2.0
        } else {
            notchWidth = defaultNotchWidth
            notchMidX = screenFrame.midX
        }

        let totalWidth = wingWidth * 2 + notchWidth
        let notchMinY = screenFrame.maxY - barHeight
        let compactFrame = NSRect(
            x: round(notchMidX - totalWidth / 2.0),
            y: round(notchMinY),
            width: round(totalWidth),
            height: round(barHeight)
        )

        return NotchLayout(
            notchWidth: notchWidth,
            barHeight: barHeight,
            compactPanelFrame: compactFrame,
            notchMidX: notchMidX,
            notchMinY: notchMinY
        )
    }

    func pinnedPanelFrame(for contentSize: NSSize) -> NSRect {
        let width = round(contentSize.width)
        let height = round(contentSize.height)
        return NSRect(
            x: round(notchMidX - width / 2.0),
            y: round(notchMinY - Self.pinnedTopGap - height),
            width: width,
            height: height
        )
    }
}
