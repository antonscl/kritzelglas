import AppKit
import ScreenCaptureKit

struct CaptureError: LocalizedError {
    let errorDescription: String?
}

/// Screenshot of one display in native pixels, without any of our own windows.
func captureScreen(_ id: CGDirectDisplayID) async throws -> CGImage {
    let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
    guard let display = content.displays.first(where: { $0.displayID == id }) else {
        throw CaptureError(errorDescription: String(localized: "The screen was not found."))
    }
    let own = content.applications.filter { $0.processID == getpid() }
    let filter = SCContentFilter(display: display, excludingApplications: own, exceptingWindows: [])
    let config = SCStreamConfiguration()
    config.width = Int(filter.contentRect.width * CGFloat(filter.pointPixelScale))
    config.height = Int(filter.contentRect.height * CGFloat(filter.pointPixelScale))
    config.captureResolution = .best
    config.showsCursor = false
    return try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
}

/// Frontmost window of the active app, in global coordinates (origin top-left of the main display).
func currentWindowBounds() -> CGRect? {
    guard let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier, pid != getpid(),
          let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
            as? [[String: Any]] else { return nil }
    // The list is ordered front to back. Layer 0 = normal windows; tiny ones are invisible helpers.
    return windows.lazy
        .filter { $0[kCGWindowOwnerPID as String] as? pid_t == pid && $0[kCGWindowLayer as String] as? Int == 0
            && ($0[kCGWindowAlpha as String] as? Double ?? 0) > 0 }
        .compactMap { ($0[kCGWindowBounds as String] as? NSDictionary).flatMap { CGRect(dictionaryRepresentation: $0) } }
        .first { $0.width > 50 && $0.height > 50 }
}

/// Cuts `area` out of the screenshot, draws the annotations onto it and returns PNG data.
/// `image` is the whole screen in pixels; `area` and the annotations are screen points, origin bottom-left.
func compose(_ screenshot: CGImage, _ annotations: [Annotation], screenSize: CGSize, area: CGRect) -> Data? {
    let scale = CGFloat(screenshot.width) / screenSize.width
    let pixels = CGRect(x: area.minX * scale, y: (screenSize.height - area.maxY) * scale, // CGImage counts from the top
                        width: area.width * scale, height: area.height * scale)
    guard let image = screenshot.cropping(to: pixels), let context = CGContext(
        data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0,
        space: image.colorSpace ?? CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
    else { return nil }
    context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    context.scaleBy(x: scale, y: scale)
    context.translateBy(x: -area.minX, y: -area.minY)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
    annotations.forEach { $0.draw() }
    NSGraphicsContext.restoreGraphicsState()
    guard let result = context.makeImage() else { return nil }
    let bitmap = NSBitmapImageRep(cgImage: result)
    bitmap.size = area.size // stores 144 dpi on Retina, so pasting shows it at its on-screen size
    return bitmap.representation(using: .png, properties: [:])
}

func copyToClipboard(_ png: Data) {
    let item = NSPasteboardItem()
    item.setData(png, forType: .png)
    if let tiff = NSBitmapImageRep(data: png)?.tiffRepresentation { item.setData(tiff, forType: .tiff) }
    NSPasteboard.general.clearContents()
    NSPasteboard.general.writeObjects([item])
}

/// The last screenshots as PNG files in the app's own folder.
struct History {
    var folder = URL.applicationSupportDirectory.appending(path: "Kritzelglas/History")
    let limit = 20

    /// Newest first. File names are timestamps, so sorting by name is sorting by time.
    var files: [URL] {
        let all = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return all.filter { $0.pathExtension == "png" }.sorted { $0.lastPathComponent > $1.lastPathComponent }
    }

    func add(_ png: Data, date: Date = .now) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true,
                                                attributes: [.posixPermissions: 0o700])
        let name = String(format: "%017.3f.png", date.timeIntervalSince1970)
        try png.write(to: folder.appending(path: name), options: .atomic)
        files.dropFirst(limit).forEach { try? FileManager.default.removeItem(at: $0) }
    }

    func clear() {
        files.forEach { try? FileManager.default.removeItem(at: $0) }
    }

    static func date(of file: URL) -> Date {
        Date(timeIntervalSince1970: Double(file.deletingPathExtension().lastPathComponent) ?? 0)
    }
}
