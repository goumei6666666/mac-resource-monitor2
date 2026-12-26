#!/usr/bin/env swift
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Generates macOS `AppIcon.iconset` PNGs for NotchMonitor (F-10.1 Proposal A:
/// dark charcoal glass tile + top notch silhouette + cyan/blue flanking pills + sparkline).
/// Uses only macOS built-in frameworks (zero external dependencies, zero network).

guard CommandLine.arguments.count >= 2 else {
    fputs("Usage: swift scripts/generate-icon.swift <output-iconset-dir>\n", stderr)
    exit(1)
}

let iconsetURL = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
try FileManager.default.createDirectory(at: iconsetURL, withIntermediateDirectories: true)

let specs: [(name: String, pixels: Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

func roundedRectPath(_ rect: CGRect, radius: CGFloat) -> CGPath {
    CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

func renderIcon(pixels: Int) -> CGImage? {
    let size = CGFloat(pixels)
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(
        data: nil,
        width: pixels,
        height: pixels,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else {
        return nil
    }

    ctx.interpolationQuality = .high
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)

    // macOS icon safe inset (~10% padding around squircle tile)
    let inset = size * 0.095
    let tileRect = CGRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2)
    let tileRadius = tileRect.width * 0.225
    let tilePath = roundedRectPath(tileRect, radius: tileRadius)

    // 1. Dark charcoal gradient background
    ctx.saveGState()
    ctx.addPath(tilePath)
    ctx.clip()

    let bgColors = [
        CGColor(red: 0.125, green: 0.145, blue: 0.195, alpha: 1.0),
        CGColor(red: 0.068, green: 0.078, blue: 0.105, alpha: 1.0)
    ] as CFArray
    if let gradient = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            gradient,
            start: CGPoint(x: tileRect.midX, y: tileRect.maxY),
            end: CGPoint(x: tileRect.midX, y: tileRect.minY),
            options: []
        )
    }

    // Subtle ambient cyan glow near top
    let glowColors = [
        CGColor(red: 0.22, green: 0.74, blue: 0.97, alpha: 0.18),
        CGColor(red: 0.22, green: 0.74, blue: 0.97, alpha: 0.0)
    ] as CFArray
    if let glow = CGGradient(colorsSpace: colorSpace, colors: glowColors, locations: [0.0, 1.0]) {
        ctx.drawRadialGradient(
            glow,
            startCenter: CGPoint(x: tileRect.midX, y: tileRect.maxY - tileRect.height * 0.16),
            startRadius: 0,
            endCenter: CGPoint(x: tileRect.midX, y: tileRect.maxY - tileRect.height * 0.16),
            endRadius: tileRect.width * 0.58,
            options: []
        )
    }

    // 2. Top simulated menu bar strip
    let barHeight = tileRect.height * 0.20
    let barRect = CGRect(x: tileRect.minX, y: tileRect.maxY - barHeight, width: tileRect.width, height: barHeight)
    ctx.setFillColor(CGColor(red: 0.03, green: 0.04, blue: 0.06, alpha: 0.45))
    ctx.fill(barRect)

    // 3. Hardware notch silhouette anchored to top edge
    let notchWidth = tileRect.width * 0.34
    let notchHeight = tileRect.height * 0.155
    let notchCorner = notchHeight * 0.42
    let notchRect = CGRect(
        x: tileRect.midX - notchWidth / 2.0,
        y: tileRect.maxY - notchHeight,
        width: notchWidth,
        height: notchHeight + notchCorner
    )
    ctx.setFillColor(CGColor(red: 0.0, green: 0.0, blue: 0.0, alpha: 1.0))
    ctx.addPath(roundedRectPath(notchRect, radius: notchCorner))
    ctx.fillPath()

    // Subtle camera lens dot inside notch
    let camRadius = max(1.0, tileRect.width * 0.022)
    let camRect = CGRect(
        x: tileRect.midX - camRadius,
        y: tileRect.maxY - notchHeight * 0.52 - camRadius,
        width: camRadius * 2,
        height: camRadius * 2
    )
    ctx.setFillColor(CGColor(red: 0.18, green: 0.25, blue: 0.36, alpha: 0.85))
    ctx.fillEllipse(in: camRect)

    // 4. Flanking compact wing pills (Left: cyan, Right: blue)
    let pillWidth = tileRect.width * 0.20
    let pillHeight = tileRect.height * 0.072
    let pillY = tileRect.maxY - barHeight * 0.52 - pillHeight / 2.0
    let pillGap = tileRect.width * 0.038

    let leftPill = CGRect(
        x: notchRect.minX - pillGap - pillWidth,
        y: pillY,
        width: pillWidth,
        height: pillHeight
    )
    let rightPill = CGRect(
        x: notchRect.maxX + pillGap,
        y: pillY,
        width: pillWidth,
        height: pillHeight
    )

    ctx.setFillColor(CGColor(red: 0.22, green: 0.74, blue: 0.97, alpha: 0.92))
    ctx.addPath(roundedRectPath(leftPill, radius: pillHeight / 2.0))
    ctx.fillPath()

    ctx.setFillColor(CGColor(red: 0.38, green: 0.65, blue: 0.98, alpha: 0.92))
    ctx.addPath(roundedRectPath(rightPill, radius: pillHeight / 2.0))
    ctx.fillPath()

    // 5. Lower glass card housing the cyan sparkline wave
    let cardMarginX = tileRect.width * 0.115
    let cardRect = CGRect(
        x: tileRect.minX + cardMarginX,
        y: tileRect.minY + tileRect.height * 0.135,
        width: tileRect.width - cardMarginX * 2,
        height: tileRect.height * 0.50
    )
    let cardRadius = cardRect.height * 0.22
    let cardPath = roundedRectPath(cardRect, radius: cardRadius)

    ctx.saveGState()
    ctx.addPath(cardPath)
    ctx.clip()

    ctx.setFillColor(CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.06))
    ctx.fill(cardRect)

    // Subtle horizontal gridlines
    let gridColor = CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.08)
    ctx.setStrokeColor(gridColor)
    ctx.setLineWidth(max(0.75, size * 0.0025))
    for fraction in [0.33, 0.66] {
        let y = cardRect.minY + cardRect.height * fraction
        ctx.move(to: CGPoint(x: cardRect.minX, y: y))
        ctx.addLine(to: CGPoint(x: cardRect.maxX, y: y))
        ctx.strokePath()
    }

    // Sparkline control points (normalized inside card)
    let pointsNormalized: [(CGFloat, CGFloat)] = [
        (0.06, 0.26),
        (0.20, 0.34),
        (0.34, 0.56),
        (0.47, 0.42),
        (0.62, 0.78),
        (0.77, 0.58),
        (0.92, 0.72)
    ]
    let points = pointsNormalized.map { nx, ny in
        CGPoint(
            x: cardRect.minX + cardRect.width * nx,
            y: cardRect.minY + cardRect.height * ny
        )
    }

    // Translucent cyan area fill under wave
    let fillPath = CGMutablePath()
    fillPath.move(to: CGPoint(x: points.first!.x, y: cardRect.minY))
    for p in points {
        fillPath.addLine(to: p)
    }
    fillPath.addLine(to: CGPoint(x: points.last!.x, y: cardRect.minY))
    fillPath.closeSubpath()

    ctx.saveGState()
    ctx.addPath(fillPath)
    ctx.clip()
    let areaColors = [
        CGColor(red: 0.22, green: 0.74, blue: 0.97, alpha: 0.38),
        CGColor(red: 0.22, green: 0.74, blue: 0.97, alpha: 0.02)
    ] as CFArray
    if let areaGrad = CGGradient(colorsSpace: colorSpace, colors: areaColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            areaGrad,
            start: CGPoint(x: cardRect.midX, y: cardRect.maxY),
            end: CGPoint(x: cardRect.midX, y: cardRect.minY),
            options: []
        )
    }
    ctx.restoreGState()

    // Crisp cyan sparkline stroke
    let linePath = CGMutablePath()
    linePath.move(to: points[0])
    for p in points.dropFirst() {
        linePath.addLine(to: p)
    }
    ctx.addPath(linePath)
    ctx.setStrokeColor(CGColor(red: 0.22, green: 0.78, blue: 0.99, alpha: 1.0))
    ctx.setLineWidth(max(1.5, size * 0.028))
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)
    ctx.strokePath()

    // Live indicator dot at end of sparkline
    if let last = points.last {
        let dotR = max(1.6, size * 0.032)
        ctx.setFillColor(CGColor(red: 0.72, green: 0.93, blue: 1.0, alpha: 1.0))
        ctx.fillEllipse(in: CGRect(x: last.x - dotR, y: last.y - dotR, width: dotR * 2, height: dotR * 2))
    }

    ctx.restoreGState() // End card clip

    // Card border
    ctx.addPath(cardPath)
    ctx.setStrokeColor(CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.14))
    ctx.setLineWidth(max(0.75, size * 0.004))
    ctx.strokePath()

    ctx.restoreGState() // End tile clip

    // Outer glass rim highlight
    ctx.addPath(tilePath)
    ctx.setStrokeColor(CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.22))
    ctx.setLineWidth(max(1.0, size * 0.007))
    ctx.strokePath()

    return ctx.makeImage()
}

for spec in specs {
    guard let image = renderIcon(pixels: spec.pixels) else {
        fputs("Error: failed to render \(spec.name)\n", stderr)
        exit(1)
    }
    let destinationURL = iconsetURL.appendingPathComponent(spec.name)
    guard let dest = CGImageDestinationCreateWithURL(
        destinationURL as CFURL,
        UTType.png.identifier as CFString,
        1,
        nil
    ) else {
        fputs("Error: failed to create PNG destination for \(spec.name)\n", stderr)
        exit(1)
    }
    CGImageDestinationAddImage(dest, image, nil)
    if !CGImageDestinationFinalize(dest) {
        fputs("Error: failed to write \(spec.name)\n", stderr)
        exit(1)
    }
}
