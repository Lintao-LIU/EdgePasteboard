import AppKit
import Foundation

enum Appearance: String, CaseIterable {
    case `default` = "Default"
    case dark = "Dark"
    case mono = "Mono"
}

enum Layer: String, CaseIterable {
    case background
    case historyCards = "history-cards"
    case clipboard
}

let canvasSize = 1024

func roundedPath(_ rect: NSRect, radius: CGFloat) -> NSBezierPath {
    NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
}

func fill(_ path: NSBezierPath, _ color: NSColor) {
    color.setFill()
    path.fill()
}

func stroke(_ path: NSBezierPath, _ color: NSColor, width: CGFloat) {
    color.setStroke()
    path.lineWidth = width
    path.stroke()
}

func colors(for appearance: Appearance) -> (background: [NSColor], rear: NSColor, middle: NSColor, board: [NSColor], detail: NSColor, line: NSColor) {
    switch appearance {
    case .default:
        return (
            [
                NSColor(calibratedRed: 0.24, green: 0.76, blue: 1.00, alpha: 1),
                NSColor(calibratedRed: 0.24, green: 0.40, blue: 0.96, alpha: 1),
                NSColor(calibratedRed: 0.42, green: 0.20, blue: 0.84, alpha: 1)
            ],
            NSColor.white.withAlphaComponent(0.17),
            NSColor.white.withAlphaComponent(0.27),
            [NSColor.white.withAlphaComponent(0.94), NSColor(calibratedRed: 0.84, green: 0.91, blue: 1.0, alpha: 0.82)],
            NSColor(calibratedRed: 0.27, green: 0.50, blue: 0.96, alpha: 0.86),
            NSColor(calibratedRed: 0.25, green: 0.37, blue: 0.68, alpha: 0.44)
        )
    case .dark:
        return (
            [
                NSColor(calibratedRed: 0.10, green: 0.34, blue: 0.61, alpha: 1),
                NSColor(calibratedRed: 0.14, green: 0.19, blue: 0.46, alpha: 1),
                NSColor(calibratedRed: 0.25, green: 0.10, blue: 0.43, alpha: 1)
            ],
            NSColor(calibratedRed: 0.68, green: 0.78, blue: 0.98, alpha: 0.16),
            NSColor(calibratedRed: 0.73, green: 0.82, blue: 1.0, alpha: 0.23),
            [NSColor(calibratedWhite: 0.22, alpha: 0.96), NSColor(calibratedRed: 0.12, green: 0.17, blue: 0.29, alpha: 0.94)],
            NSColor(calibratedRed: 0.42, green: 0.67, blue: 1.0, alpha: 0.92),
            NSColor(calibratedRed: 0.60, green: 0.72, blue: 0.95, alpha: 0.64)
        )
    case .mono:
        return (
            [
                NSColor(calibratedWhite: 0.73, alpha: 1),
                NSColor(calibratedWhite: 0.48, alpha: 1),
                NSColor(calibratedWhite: 0.30, alpha: 1)
            ],
            NSColor.white.withAlphaComponent(0.17),
            NSColor.white.withAlphaComponent(0.25),
            [NSColor(calibratedWhite: 0.96, alpha: 0.94), NSColor(calibratedWhite: 0.78, alpha: 0.88)],
            NSColor(calibratedWhite: 0.30, alpha: 0.92),
            NSColor(calibratedWhite: 0.36, alpha: 0.60)
        )
    }
}
func render(appearance: Appearance, layer: Layer) throws -> Data {
    guard let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: canvasSize,
        pixelsHigh: canvasSize,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ), let context = NSGraphicsContext(bitmapImageRep: bitmap) else {
        throw CocoaError(.fileWriteUnknown)
    }

    bitmap.size = NSSize(width: canvasSize, height: canvasSize)
    let palette = colors(for: appearance)

    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    NSGraphicsContext.current = context
    context.shouldAntialias = true
    context.imageInterpolation = .high
    NSColor.clear.setFill()
    NSRect(x: 0, y: 0, width: canvasSize, height: canvasSize).fill()

    switch layer {
    case .background:
        let tile = roundedPath(NSRect(x: 66, y: 66, width: 892, height: 892), radius: 218)
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(appearance == .dark ? 0.42 : 0.30)
        shadow.shadowBlurRadius = 52
        shadow.shadowOffset = NSSize(width: 0, height: -24)
        shadow.set()
        NSGradient(colors: palette.background)?.draw(in: tile, angle: -58)
        shadow.shadowColor = .clear
        shadow.set()

        NSGraphicsContext.saveGraphicsState()
        tile.addClip()
        let glow = NSGradient(colorsAndLocations:
            (NSColor.white.withAlphaComponent(appearance == .dark ? 0.18 : 0.42), 0.0),
            (NSColor.white.withAlphaComponent(0.0), 1.0)
        )
        glow?.draw(
            fromCenter: NSPoint(x: 260, y: 825), radius: 0,
            toCenter: NSPoint(x: 310, y: 760), radius: 560,
            options: []
        )
        fill(
            roundedPath(NSRect(x: 118, y: 112, width: 788, height: 150), radius: 75),
            appearance == .mono ? NSColor.black.withAlphaComponent(0.14) : NSColor(calibratedRed: 0.10, green: 0.09, blue: 0.34, alpha: 0.18)
        )
        NSGraphicsContext.restoreGraphicsState()
        stroke(tile, NSColor.white.withAlphaComponent(0.24), width: 8)

    case .historyCards:
        let rear = roundedPath(NSRect(x: 194, y: 292, width: 636, height: 470), radius: 92)
        fill(rear, palette.rear)
        stroke(rear, NSColor.white.withAlphaComponent(0.30), width: 7)

        let middle = roundedPath(NSRect(x: 222, y: 246, width: 580, height: 510), radius: 88)
        fill(middle, palette.middle)
        stroke(middle, NSColor.white.withAlphaComponent(0.40), width: 7)

    case .clipboard:
        let board = roundedPath(NSRect(x: 254, y: 198, width: 516, height: 548), radius: 84)
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(appearance == .dark ? 0.42 : 0.24)
        shadow.shadowBlurRadius = 34
        shadow.shadowOffset = NSSize(width: 0, height: -14)
        shadow.set()
        NSGradient(colors: palette.board)?.draw(in: board, angle: -90)
        shadow.shadowColor = .clear
        shadow.set()
        stroke(board, NSColor.white.withAlphaComponent(appearance == .dark ? 0.42 : 0.80), width: 8)

        let clip = roundedPath(NSRect(x: 352, y: 682, width: 320, height: 118), radius: 59)
        fill(clip, appearance == .dark ? NSColor(calibratedWhite: 0.34, alpha: 0.98) : NSColor.white.withAlphaComponent(0.96))
        stroke(clip, NSColor.white.withAlphaComponent(appearance == .dark ? 0.35 : 0.96), width: 6)
        fill(roundedPath(NSRect(x: 430, y: 717, width: 164, height: 34), radius: 17), palette.detail.withAlphaComponent(0.58))

        for row in 0..<3 {
            let y = CGFloat(545 - row * 116)
            fill(roundedPath(NSRect(x: 324, y: y, width: 54, height: 54), radius: 27), palette.detail)
            let width: CGFloat = row == 1 ? 246 : 302
            fill(roundedPath(NSRect(x: 410, y: y + 11, width: width, height: 32), radius: 16), palette.line)
        }
    }

    guard let data = bitmap.representation(using: .png, properties: [:]) else {
        throw CocoaError(.fileWriteUnknown)
    }
    return data
}

guard CommandLine.arguments.count == 2 else {
    FileHandle.standardError.write(Data("Usage: swift generate_icon_layers.swift <output-directory>\n".utf8))
    exit(2)
}

let root = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
for appearance in Appearance.allCases {
    let directory = root.appendingPathComponent(appearance.rawValue, isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    for layer in Layer.allCases {
        let destination = directory.appendingPathComponent("\(layer.rawValue).png")
        try render(appearance: appearance, layer: layer).write(to: destination, options: .atomic)
        print(destination.path)
    }
}
