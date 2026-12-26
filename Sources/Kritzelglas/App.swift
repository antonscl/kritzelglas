import AppKit
import KeyboardShortcuts
import Sparkle
import SwiftUI

extension KeyboardShortcuts.Name {
    static let toggle = Self("toggle", default: .init(.a, modifiers: [.command, .option]))
    /// Only enabled while the overlay is open.
    static let passthrough = Self("passthrough", default: .init(.k, modifiers: [.command, .option]))
}

@main
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    /// Only exists while the icon is switched on in the settings.
    private var statusItem: NSStatusItem?
    private var overlay: Overlay?
    private var capturing = false
    private let history = History()
    private var thumbnails: [URL: NSImage] = [:]
    /// Looks for a new version once a day; the feed and its key are in Info.plist (SU…).
    private var updater: SPUStandardUpdaterController!
    private var settings: NSWindow?

    static func main() {
        if CommandLine.arguments.contains("--selftest") { return selfTest() }
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        UserDefaults.standard.register(defaults: [UserDefaults.showMenuBarIcon: true])
        updateStatusItem()
        NotificationCenter.default.addObserver(self, selector: #selector(defaultsChanged),
                                               name: UserDefaults.didChangeNotification, object: nil)
        NSApp.mainMenu = editMenu()

        KeyboardShortcuts.onKeyDown(for: .toggle) { [unowned self] in toggle() }
        KeyboardShortcuts.onKeyDown(for: .passthrough) { [unowned self] in overlay?.togglePassthrough() }
        KeyboardShortcuts.disable(.passthrough)

        updater = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)

        // Opened by hand: show the settings. As a login item, start quietly.
        let event = NSAppleEventManager.shared().currentAppleEvent
        if event?.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue != keyAELaunchedAsLogInItem { showSettings() }
    }

    /// Opened again while running, for example from the Applications folder.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        if overlay == nil { showSettings() }
        return false
    }

    /// May arrive on any thread and also for unrelated changes.
    @objc private func defaultsChanged() { DispatchQueue.main.async { [self] in updateStatusItem() } }

    private func updateStatusItem() {
        let show = UserDefaults.standard.bool(forKey: UserDefaults.showMenuBarIcon)
        if show, statusItem == nil {
            let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            item.button?.image = menuBarIcon()
            item.menu = NSMenu()
            item.menu?.delegate = self
            statusItem = item
        } else if !show, let item = statusItem {
            NSStatusBar.system.removeStatusItem(item)
            statusItem = nil
        }
    }

    @objc private func showSettings() {
        if settings == nil {
            let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(updater: updater.updater)))
            window.styleMask = [.titled, .closable, .fullSizeContentView]
            window.title = "Kritzelglas"
            window.titleVisibility = .hidden
            window.titlebarAppearsTransparent = true
            window.isMovableByWindowBackground = true
            window.isReleasedWhenClosed = false
            window.center()
            settings = window
        }
        NSApp.activate(ignoringOtherApps: true)
        settings?.makeKeyAndOrderFront(nil)
    }

    /// Never visible (no Dock icon), but makes ⌘C/⌘V/⌘X/⌘A work while typing on the overlay, and ⌘W/⌘Q in the settings.
    private func editMenu() -> NSMenu {
        let edit = NSMenu(title: String(localized: "Edit"))
        edit.addItem(withTitle: String(localized: "Cut"), action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: String(localized: "Copy"), action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: String(localized: "Paste"), action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: String(localized: "Select All"), action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        edit.addItem(withTitle: "", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        edit.addItem(withTitle: "", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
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
        menu.addItem(.separator())
        menu.addItem(withTitle: String(localized: "Settings…"), action: #selector(showSettings), keyEquivalent: ",").target = self
        let update = menu.addItem(withTitle: String(localized: "Check for Updates…"),
                                  action: #selector(SPUStandardUpdaterController.checkForUpdates(_:)), keyEquivalent: "")
        update.target = updater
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
