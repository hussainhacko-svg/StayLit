#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Foundation

// Renders a macOS HIG-aligned app icon for StayLit at every standard macOS icon resolution
// (16x16 through 512x512@2x) and writes Resources/AppIcon.icns directly.

let scriptURL = URL(fileURLWithPath: CommandLine.arguments[0]).standardizedFileURL
let rootURL = scriptURL.deletingLastPathComponent().deletingLastPathComponent()
let resourcesURL = rootURL.appendingPathComponent("Resources", isDirectory: true)
let outputICNS = resourcesURL.appendingPathComponent("AppIcon.icns")

try FileManager.default.createDirectory(at: resourcesURL, withIntermediateDirectories: true)

func renderIcon(pixelSize size: Int, scaleFactor: Int) -> Data? {
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: size,
        pixelsHigh: size,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else {
        return nil
    }

    NSGraphicsContext.saveGraphicsState()
    guard let graphicsContext = NSGraphicsContext(bitmapImageRep: rep) else {
        NSGraphicsContext.restoreGraphicsState()
        return nil
    }
    NSGraphicsContext.current = graphicsContext
    let ctx = graphicsContext.cgContext
    let k = CGFloat(size) / 1024.0

    // Use top-left coordinate space matching standard icon grid coordinates.
    ctx.translateBy(x: 0, y: CGFloat(size))
    ctx.scaleBy(x: 1, y: -1)

    // macOS icon grid: 824x824 body centered on a 1024x1024 canvas.
    let body = CGRect(x: 100 * k, y: 100 * k, width: 824 * k, height: 824 * k)
    let tile = NSBezierPath(roundedRect: body, xRadius: 185 * k, yRadius: 185 * k)

    // The tile (shadow, black glass, rim, highlight) is identical to the Tbaredge and WattBar icons.
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.35)
    shadow.shadowBlurRadius = 24 * k
    shadow.shadowOffset = NSSize(width: 0, height: -10 * k)
    shadow.set()
    NSColor.black.setFill()
    tile.fill()
    NSGraphicsContext.restoreGraphicsState()

    // Black glass: a faint lift at the top, deep black at the bottom.
    NSGradient(starting: NSColor(white: 0.17, alpha: 1), ending: NSColor(white: 0.02, alpha: 1))?
        .draw(in: tile, angle: 90)

    // Glass rim: a thin light edge, plus a soft highlight from the top-left.
    NSGraphicsContext.saveGraphicsState()
    tile.addClip()
    let rim = NSBezierPath(roundedRect: body.insetBy(dx: 2 * k, dy: 2 * k), xRadius: 183 * k, yRadius: 183 * k)
    rim.lineWidth = 4 * k
    NSColor(white: 1, alpha: 0.16).setStroke()
    rim.stroke()
    let highlightCenter = NSPoint(x: body.minX + body.width * 0.3, y: body.minY + body.height * 0.05)
    NSGradient(colors: [NSColor(white: 1, alpha: 0.10), NSColor(white: 1, alpha: 0)])?
        .draw(fromCenter: highlightCenter, radius: 0, toCenter: highlightCenter, radius: body.width * 0.75, options: [])
    NSGraphicsContext.restoreGraphicsState()

    // White sun: solid core and 8 round-capped rays, with the same stroke weight and extent as WattBar's gauge.
    let center = NSPoint(x: 512 * k, y: 512 * k)
    let coreRadius = 112 * k
    NSColor.white.set()
    NSBezierPath(ovalIn: CGRect(
        x: center.x - coreRadius, y: center.y - coreRadius, width: coreRadius * 2, height: coreRadius * 2
    )).fill()

    let rays = NSBezierPath()
    rays.lineWidth = (size <= 32 ? 64 : 54) * k
    rays.lineCapStyle = .round
    for index in 0..<8 {
        let angle = CGFloat(index) * .pi / 4
        rays.move(to: NSPoint(x: center.x + cos(angle) * 196 * k, y: center.y + sin(angle) * 196 * k))
        rays.line(to: NSPoint(x: center.x + cos(angle) * 239 * k, y: center.y + sin(angle) * 239 * k))
    }
    rays.stroke()

    NSGraphicsContext.restoreGraphicsState()

    let points = size / scaleFactor
    rep.size = NSSize(width: points, height: points)
    return rep.representation(using: .png, properties: [:])
}

// Standard macOS PNG-in-ICNS chunks (16x16 through 512x512@2x / 1024x1024).
let specs: [(String, Int, Int)] = [
    ("icp4", 16, 1),   // 16x16 @1x
    ("ic11", 32, 2),   // 16x16 @2x
    ("icp5", 32, 1),   // 32x32 @1x
    ("ic12", 64, 2),   // 32x32 @2x
    ("ic07", 128, 1),  // 128x128 @1x
    ("ic13", 256, 2),  // 128x128 @2x
    ("ic08", 256, 1),  // 256x256 @1x
    ("ic14", 512, 2),  // 256x256 @2x
    ("ic09", 512, 1),  // 512x512 @1x
    ("ic10", 1024, 2), // 512x512 @2x
]

func appendBigEndian(_ value: UInt32, to data: inout Data) {
    var be = value.bigEndian
    withUnsafeBytes(of: &be) { data.append(contentsOf: $0) }
}

var bodyData = Data()
for (osType, px, scale) in specs {
    guard let pngData = renderIcon(pixelSize: px, scaleFactor: scale) else {
        fputs("Failed to render \(osType) (\(px)px)\n", stderr)
        exit(1)
    }
    bodyData.append(contentsOf: osType.utf8)
    appendBigEndian(UInt32(8 + pngData.count), to: &bodyData)
    bodyData.append(pngData)
}

var icnsData = Data()
icnsData.append(contentsOf: "icns".utf8)
appendBigEndian(UInt32(8 + bodyData.count), to: &icnsData)
icnsData.append(bodyData)

try icnsData.write(to: outputICNS, options: .atomic)

if let previewIdx = CommandLine.arguments.firstIndex(of: "--preview"),
   previewIdx + 1 < CommandLine.arguments.count {
    guard let preview = renderIcon(pixelSize: 512, scaleFactor: 1) else {
        fputs("Failed to render preview PNG\n", stderr)
        exit(1)
    }
    let previewURL = URL(fileURLWithPath: CommandLine.arguments[previewIdx + 1])
    try preview.write(to: previewURL, options: .atomic)
}

print("Generated \(outputICNS.path) (\(icnsData.count) bytes)")
