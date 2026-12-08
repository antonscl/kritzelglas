import AppKit
import KeyboardShortcuts

extension KeyboardShortcuts.Name {
    static let toggle = Self("toggle", default: .init(.a, modifiers: [.command, .option]))
    /// Only enabled while the overlay is open.
    static let passthrough = Self("passthrough", default: .init(.k, modifiers: [.command, .option]))
}

@main
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private var overlay: Overlay?
    private var capturing = false
    private let history = History()
    private var thumbnails: [URL: NSImage] = [:]

    static func main() {
        if CommandLine.arguments.contains("--selftest") { return selfTest() }
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "pencil.and.outline", accessibilityDescription: "Kritzelglas")
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
        NSApp.mainMenu = editMenu()

        KeyboardShortcuts.onKeyDown(for: .toggle) { [unowned self] in toggle() }
        KeyboardShortcuts.onKeyDown(for: .passthrough) { [unowned self] in overlay?.togglePassthrough() }
        KeyboardShortcuts.disable(.passthrough)
    }

    /// Never visible (no Dock icon), but makes ⌘C/⌘V/⌘X/⌘A work while typing on the overlay.
    private func editMenu() -> NSMenu {
        let edit = NSMenu(title: String(localized: "Edit"))
        edit.addItem(withTitle: String(localized: "Cut"), action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: String(localized: "Copy"), action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: String(localized: "Paste"), action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: String(localized: "Select All"), action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        let main = NSMenu()
        main.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = edit
        return main
    }

    // MARK: - Overlay

    @objc private func toggle() {
        if overlay != nil { return finish() }
        guard CGPreflightScreenCaptureAccess() || CGRequestScreenCaptureAccess() else { return showPermissionHelp() }
        overlay = Overlay(onCancel: { [unowned self] in close() })
        KeyboardShortcuts.enable(.passthrough)
    }

    private func close() {
        overlay?.close()
        overlay = nil
        KeyboardShortcuts.disable(.passthrough)
    }

    private func finish() {
        guard let overlay, !capturing else { return }
        overlay.commitText()
        // The current window, on the screen showing most of it. Without a window (empty desktop):
        // the whole screen drawn on last, otherwise the one with the mouse.
        let window = currentWindowBounds()
        func visible(_ screen: NSScreen) -> CGFloat {
            let part = CGDisplayBounds(screen.displayID).intersection(window ?? .null)
            return part.isNull ? 0 : part.width * part.height
        }
        let best = NSScreen.screens.max { visible($0) < visible($1) }.flatMap { visible($0) > 0 ? $0 : nil }
        let fallback = overlay.model.annotations.last?.screen ?? NSScreen.underMouse.displayID
        guard let screen = best ?? NSScreen.screens.first(where: { $0.displayID == fallback }) else { return close() }
        let id = screen.displayID
        var area = CGRect(origin: .zero, size: screen.frame.size)
        if best != nil, let window {
            let display = CGDisplayBounds(id)
            let part = window.intersection(display)
            area = CGRect(x: part.minX - display.minX, y: display.maxY - part.maxY, width: part.width, height: part.height)
        }
        capturing = true
        Task { @MainActor in
            defer { capturing = false }
            do {
                let image = try await captureScreen(id)
                guard self.overlay === overlay else { return } // cancelled meanwhile
                let annotations = overlay.model.annotations.filter { $0.screen == id }
                guard let png = compose(image, annotations, screenSize: screen.frame.size, area: area) else {
                    throw CaptureError(errorDescription: String(localized: "The image could not be created."))
                }
                copyToClipboard(png)
                close()
                try history.add(png)
            } catch {
                // The overlay stays open, so the drawing is not lost.
                show(NSAlert(error: error))
            }
        }
    }

    @discardableResult
    private func show(_ alert: NSAlert) -> NSApplication.ModalResponse {
        NSApp.activate(ignoringOtherApps: true)
        alert.window.level = .init(NSWindow.Level.screenSaver.rawValue + 3)
        return alert.runModal()
    }

    private func showPermissionHelp() {
        let alert = NSAlert()
        alert.messageText = String(localized: "Screen Recording permission is missing")
        alert.informativeText = String(localized: """
            Kritzelglas cannot take screenshots without it.

            System Settings → Privacy & Security → Screen & System Audio Recording → enable Kritzelglas. \
            Then quit and reopen Kritzelglas.
            """)
        alert.addButton(withTitle: String(localized: "Open System Settings"))
        alert.addButton(withTitle: String(localized: "Cancel"))
        if show(alert) == .alertFirstButtonReturn {
            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!)
        }
    }

    // MARK: - Menu & history

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let start = menu.addItem(withTitle: String(localized: "Start Drawing / Take Screenshot"), action: #selector(toggle), keyEquivalent: "")
        start.target = self
        start.setShortcut(for: .toggle)
        menu.addItem(.separator())

        let files = history.files
        thumbnails = thumbnails.filter { files.contains($0.key) }
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        formatter.timeStyle = .medium
        formatter.doesRelativeDateFormatting = true
        if files.isEmpty {
            menu.addItem(withTitle: String(localized: "No screenshots yet"), action: nil, keyEquivalent: "")
        }
        for file in files {
            let item = menu.addItem(withTitle: formatter.string(from: History.date(of: file)),
                                    action: #selector(copyAgain), keyEquivalent: "")
            item.target = self
            item.representedObject = file
            item.image = thumbnail(file)
        }

        menu.addItem(.separator())
        let clear = menu.addItem(withTitle: String(localized: "Clear History"), action: files.isEmpty ? nil : #selector(clearHistory), keyEquivalent: "")
        clear.target = self
        menu.addItem(withTitle: String(localized: "Quit"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    }

    private func thumbnail(_ file: URL) -> NSImage? {
        if let cached = thumbnails[file] { return cached }
        let options = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: 240] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(file as CFURL, nil),
              let small = CGImageSourceCreateThumbnailAtIndex(source, 0, options) else { return nil }
        let image = NSImage(cgImage: small, size: CGSize(width: small.width / 2, height: small.height / 2))
        thumbnails[file] = image
        return image
    }

    @objc private func copyAgain(_ item: NSMenuItem) {
        guard let file = item.representedObject as? URL, let png = try? Data(contentsOf: file) else { return }
        copyToClipboard(png)
    }

    @objc private func clearHistory() { history.clear() }
}
