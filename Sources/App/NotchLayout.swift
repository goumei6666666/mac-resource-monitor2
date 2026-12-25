import AppKit

/// Computes notch-aligned panel geometry for a single M2 MacBook Air display (no multi-display R-9 scope).
struct NotchLayout {
    static let defaultNotchWidth: CGFloat = 188
    static let defaultBarHeight: CGFloat = 32
    static let wingWidth: CGFloat = 152
    static let pinnedTopGap: CGFloat = 6

    let notchWidth: CGFloat
    let barHeight: CGFloat
    let compactPanelFrame: NSRect
    let notchMidX: CGFloat
    let notchMinY: CGFloat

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
