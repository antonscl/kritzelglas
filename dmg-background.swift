// Draws the DMG window background: swift dmg-background.swift <output folder>
import AppKit

let size = NSSize(width: 660, height: 420)
for scale in [1, 2] {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width) * scale, pixelsHigh: Int(size.height) * scale,
                                  bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                  colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    bitmap.size = size
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    NSColor.white.setFill()
    NSRect(origin: .zero, size: size).fill()

    // Arrow between the two icons (their centers are 190 points below the top, see dmg.sh).
    let arrow = NSBezierPath()
    arrow.move(to: NSPoint(x: 272, y: 230))
    arrow.line(to: NSPoint(x: 384, y: 230))
    arrow.move(to: NSPoint(x: 356, y: 258))
    arrow.line(to: NSPoint(x: 386, y: 230))
    arrow.line(to: NSPoint(x: 356, y: 202))
    arrow.lineWidth = 10
    arrow.lineCapStyle = .round
    arrow.lineJoinStyle = .round
    NSColor(srgbRed: 0.95, green: 0.27, blue: 0.23, alpha: 1).setStroke()
    arrow.stroke()

    let text = NSAttributedString(string: "Drag the icon into the Applications Folder", attributes: [
        .font: NSFont.systemFont(ofSize: 20, weight: .medium), .foregroundColor: NSColor(white: 0.2, alpha: 1)])
    text.draw(at: NSPoint(x: (size.width - text.size().width) / 2, y: 56))
    try bitmap.representation(using: .png, properties: [:])!
        .write(to: URL(filePath: CommandLine.arguments[1]).appending(path: "\(scale)x.png"))
}
