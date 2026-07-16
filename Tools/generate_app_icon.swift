import AppKit
import Foundation

guard CommandLine.arguments.count == 2 else {
    FileHandle.standardError.write(Data("Usage: swift generate_app_icon.swift <output.png>\n".utf8))
    exit(2)
}

let canvasSize = 1024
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
) else {
    exit(3)
}

bitmap.size = NSSize(width: canvasSize, height: canvasSize)
guard let context = NSGraphicsContext(bitmapImageRep: bitmap) else { exit(4) }

func roundedPath(_ rect: NSRect, radius: CGFloat) -> NSBezierPath {
    NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
}

func fill(_ path: NSBezierPath, color: NSColor) {
    color.setFill()
    path.fill()
}

func stroke(_ path: NSBezierPath, color: NSColor, width: CGFloat) {
    color.setStroke()
    path.lineWidth = width
    path.stroke()
}

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = context
context.shouldAntialias = true
context.imageInterpolation = .high
NSColor.clear.setFill()
NSRect(x: 0, y: 0, width: canvasSize, height: canvasSize).fill()

let tileRect = NSRect(x: 66, y: 66, width: 892, height: 892)
let tile = roundedPath(tileRect, radius: 218)
let shadow = NSShadow()
shadow.shadowColor = NSColor.black.withAlphaComponent(0.30)
shadow.shadowBlurRadius = 52
shadow.shadowOffset = NSSize(width: 0, height: -24)
shadow.set()
NSGradient(colors: [
    NSColor(calibratedRed: 0.24, green: 0.76, blue: 1.00, alpha: 1),
    NSColor(calibratedRed: 0.24, green: 0.40, blue: 0.96, alpha: 1),
    NSColor(calibratedRed: 0.42, green: 0.20, blue: 0.84, alpha: 1)
])?.draw(in: tile, angle: -58)

NSGraphicsContext.saveGraphicsState()
tile.addClip()
let glow = NSGradient(colorsAndLocations:
    (NSColor.white.withAlphaComponent(0.48), 0.0),
    (NSColor.white.withAlphaComponent(0.0), 1.0)
)
glow?.draw(
    fromCenter: NSPoint(x: 260, y: 825),
    radius: 0,
    toCenter: NSPoint(x: 310, y: 760),
    radius: 560,
    options: []
)
fill(
    roundedPath(NSRect(x: 118, y: 112, width: 788, height: 150), radius: 75),
    color: NSColor(calibratedRed: 0.12, green: 0.12, blue: 0.42, alpha: 0.16)
)
NSGraphicsContext.restoreGraphicsState()

shadow.shadowColor = .clear
shadow.set()
let rearCard = roundedPath(NSRect(x: 194, y: 292, width: 636, height: 470), radius: 92)
fill(rearCard, color: NSColor.white.withAlphaComponent(0.16))
stroke(rearCard, color: NSColor.white.withAlphaComponent(0.28), width: 7)

let middleCard = roundedPath(NSRect(x: 222, y: 246, width: 580, height: 510), radius: 88)
fill(middleCard, color: NSColor.white.withAlphaComponent(0.24))
stroke(middleCard, color: NSColor.white.withAlphaComponent(0.38), width: 7)

let boardRect = NSRect(x: 254, y: 198, width: 516, height: 548)
let board = roundedPath(boardRect, radius: 84)
let boardShadow = NSShadow()
boardShadow.shadowColor = NSColor(calibratedWhite: 0.08, alpha: 0.22)
boardShadow.shadowBlurRadius = 34
boardShadow.shadowOffset = NSSize(width: 0, height: -14)
boardShadow.set()
NSGradient(colors: [
    NSColor.white.withAlphaComponent(0.92),
    NSColor(calibratedRed: 0.88, green: 0.94, blue: 1.0, alpha: 0.72)
])?.draw(in: board, angle: -90)
shadow.shadowColor = .clear
shadow.set()
stroke(board, color: NSColor.white.withAlphaComponent(0.78), width: 8)

let clip = roundedPath(NSRect(x: 352, y: 682, width: 320, height: 118), radius: 59)
fill(clip, color: NSColor.white.withAlphaComponent(0.94))
stroke(clip, color: NSColor.white.withAlphaComponent(0.96), width: 6)
let clipInset = roundedPath(NSRect(x: 430, y: 717, width: 164, height: 34), radius: 17)
fill(clipInset, color: NSColor(calibratedRed: 0.26, green: 0.48, blue: 0.93, alpha: 0.45))

let dotColor = NSColor(calibratedRed: 0.27, green: 0.50, blue: 0.96, alpha: 0.84)
let lineColor = NSColor(calibratedRed: 0.25, green: 0.37, blue: 0.68, alpha: 0.42)
for row in 0..<3 {
    let y = CGFloat(545 - row * 116)
    fill(roundedPath(NSRect(x: 324, y: y, width: 54, height: 54), radius: 27), color: dotColor)
    let width: CGFloat = row == 1 ? 246 : 302
    fill(roundedPath(NSRect(x: 410, y: y + 11, width: width, height: 32), radius: 16), color: lineColor)
}

stroke(tile, color: NSColor.white.withAlphaComponent(0.22), width: 8)
NSGraphicsContext.restoreGraphicsState()

guard let png = bitmap.representation(using: .png, properties: [:]) else { exit(5) }
let outputURL = URL(fileURLWithPath: CommandLine.arguments[1])
try png.write(to: outputURL, options: .atomic)
