import AppKit
import KeyboardShortcuts
import Sparkle
import SwiftUI

extension Color {
    /// The red of the app icon.
    static let brand = Color(red: 0.95, green: 0.27, blue: 0.23)
}

extension UserDefaults {
    static let showMenuBarIcon = "showMenuBarIcon"
}

/// The arrow of the app icon (AppIcon.icon/Assets/scribble.svg) as a menu bar symbol.
func menuBarIcon() -> NSImage {
    let image = NSImage(size: CGSize(width: 18, height: 18), flipped: true) { _ in
        // The arrow spans 240...784 × 222...784 of the 1024 px drawing; it gets 16 of the 18 points.
        let fit = NSAffineTransform()
        fit.translateX(by: 9, yBy: 9)
        fit.scale(by: 16 / 562)
        fit.translateX(by: -512, yBy: -503)
        fit.concat()
        let path = NSBezierPath()
        path.move(to: CGPoint(x: 288, y: 736))
        path.curve(to: CGPoint(x: 720, y: 300), controlPoint1: CGPoint(x: 330, y: 530), controlPoint2: CGPoint(x: 490, y: 360))
        path.move(to: CGPoint(x: 520, y: 270))
        path.line(to: CGPoint(x: 736, y: 296))
        path.line(to: CGPoint(x: 696, y: 510))
        path.lineWidth = 80
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        path.stroke()
        return true
    }
    image.isTemplate = true // macOS colors it to match the menu bar
    image.accessibilityDescription = "Kritzelglas"
    return image
}

struct SettingsView: View {
    @AppStorage(UserDefaults.showMenuBarIcon) private var showMenuBarIcon = true
    @State private var automaticUpdates: Bool
    private let updater: SPUUpdater

    init(updater: SPUUpdater) {
        self.updater = updater
        _automaticUpdates = State(initialValue: updater.automaticallyChecksForUpdates)
    }

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 4) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 88, height: 88)
                Text(verbatim: "Kritzelglas").font(.title2.bold())
                Text("Version \(version)").font(.callout).foregroundStyle(.secondary)
            }
            .padding(.top, 8)

            Form {
                Section {
                    Toggle(isOn: $showMenuBarIcon) {
                        Text("Show in menu bar")
                        Text("Without the icon, the shortcuts keep working. Open Kritzelglas again to get back here.")
                    }
                }
                Section("Shortcuts") {
                    shortcut("Start Drawing / Take Screenshot", .toggle)
                    shortcut("Click through", .passthrough)
                }
                Section("Updates") {
                    Toggle("Check for updates automatically", isOn: $automaticUpdates)
                        .onChange(of: automaticUpdates) { updater.automaticallyChecksForUpdates = automaticUpdates }
                    Button("Check for Updates…") { updater.checkForUpdates() }
                }
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
            .scrollDisabled(true)
            .toggleStyle(.switch)

            Button("Quit Kritzelglas") { NSApp.terminate(nil) }
                .padding(.bottom, 20)
        }
        .tint(.brand)
        .frame(width: 420)
        .fixedSize()
    }

    private func shortcut(_ title: LocalizedStringKey, _ name: KeyboardShortcuts.Name) -> some View {
        LabeledContent(title) {
            Text(verbatim: KeyboardShortcuts.getShortcut(for: name)?.description ?? "–")
                .font(.system(.body, design: .rounded).weight(.medium))
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 6))
        }
    }
}
