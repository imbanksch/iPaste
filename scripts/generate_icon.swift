#!/usr/bin/env swift
import AppKit
import Foundation

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let out = root
    .appendingPathComponent("iPaste/Resources/Assets.xcassets/AppIcon.appiconset", isDirectory: true)

let sizes: [(String, CGFloat)] = [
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

try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)

for (name, size) in sizes {
    guard let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: Int(size),
        pixelsHigh: Int(size),
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else {
        throw NSError(domain: "iPasteIcon", code: 1)
    }
    bitmap.size = NSSize(width: size, height: size)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)

    NSColor(calibratedRed: 0.15, green: 0.48, blue: 0.85, alpha: 1).setFill()
    NSBezierPath(roundedRect: NSRect(x: size * 0.08, y: size * 0.08, width: size * 0.84, height: size * 0.84), xRadius: size * 0.2, yRadius: size * 0.2).fill()

    NSColor(calibratedWhite: 0.98, alpha: 1).setFill()
    NSBezierPath(roundedRect: NSRect(x: size * 0.25, y: size * 0.18, width: size * 0.5, height: size * 0.61), xRadius: size * 0.06, yRadius: size * 0.06).fill()

    NSColor(calibratedRed: 0.08, green: 0.22, blue: 0.4, alpha: 1).setFill()
    NSBezierPath(roundedRect: NSRect(x: size * 0.35, y: size * 0.69, width: size * 0.3, height: size * 0.18), xRadius: size * 0.05, yRadius: size * 0.05).fill()

    NSColor(calibratedRed: 0.28, green: 0.36, blue: 0.46, alpha: 1).setStroke()
    for y in [0.58, 0.47, 0.36] as [CGFloat] {
        let path = NSBezierPath()
        path.lineWidth = max(1, size * 0.025)
        path.move(to: NSPoint(x: size * 0.34, y: size * y))
        path.line(to: NSPoint(x: size * 0.66, y: size * y))
        path.stroke()
    }

    NSGraphicsContext.restoreGraphicsState()
    guard let png = bitmap.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "iPasteIcon", code: 1)
    }
    try png.write(to: out.appendingPathComponent(name), options: .atomic)
}
