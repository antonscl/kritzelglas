import AppKit

/// `Kritzelglas --selftest [sample.png]`: checks compositing and history without needing any permission.
func selfTest() {
    func check(_ ok: Bool, _ what: String) {
        guard !ok else { return }
        print("FAIL: \(what)")
        exit(1)
    }

    // A white 2x "screen" of 400×200 points.
    let context = CGContext(data: nil, width: 800, height: 400, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.setFillColor(.white)
    context.fill(CGRect(x: 0, y: 0, width: 800, height: 400))
    let red = NSColor(srgbRed: 1, green: 0, blue: 0, alpha: 1)
    func shape(_ tool: Tool, _ a: (Int, Int), _ b: (Int, Int), _ text: String = "") -> Annotation {
        Annotation(tool: tool, points: [CGPoint(x: a.0, y: a.1), CGPoint(x: b.0, y: b.1)], color: red, width: 6, text: text)
    }
    let png = compose(context.makeImage()!, [
        shape(.line, (20, 30), (380, 30)),
        shape(.arrow, (20, 60), (150, 140)),
        shape(.rect, (170, 60), (260, 140)),
        shape(.ellipse, (280, 60), (380, 140)),
        shape(.text, (20, 190), (20, 190), "Hallo Welt\nzweite Zeile"),
    ], pointSize: CGSize(width: 400, height: 200))!

    let bitmap = NSBitmapImageRep(data: png)!
    check(bitmap.pixelsWide == 800 && bitmap.pixelsHigh == 400, "full pixel resolution")
    // colorAt counts from the top, annotations from the bottom: point y=30 is pixel row 340.
    check(bitmap.colorAt(x: 400, y: 340)!.greenComponent < 0.2, "line is drawn at 2x position")
    check(bitmap.colorAt(x: 400, y: 380)!.greenComponent > 0.9, "background is untouched")
    if let path = CommandLine.arguments.drop(while: { $0 != "--selftest" }).dropFirst().first {
        try! png.write(to: URL(filePath: path))
    }

    let history = History(folder: URL.temporaryDirectory.appending(path: "kritzelglas-test-\(getpid())"))
    defer { try? FileManager.default.removeItem(at: history.folder) }
    for second in 0..<25 { try! history.add(png, date: Date(timeIntervalSince1970: 1000 + Double(second))) }
    check(history.files.count == 20, "history is limited to 20")
    check(History.date(of: history.files[0]).timeIntervalSince1970 == 1024, "newest first")
    history.clear()
    check(history.files.isEmpty, "history can be cleared")
    print("selftest ok")
}
