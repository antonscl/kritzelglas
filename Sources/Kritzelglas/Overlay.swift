import AppKit
import SwiftUI

extension NSScreen {
    var displayID: CGDirectDisplayID {
        deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as! CGDirectDisplayID
    }

    static var underMouse: NSScreen {
        screens.first { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) } ?? screens[0]
    }
}

final class Model: ObservableObject {
    @Published var tool = Tool.pen
    @Published var color = NSColor.systemRed { didSet { onStyleChange() } }
    @Published var width: CGFloat = 6 { didSet { onStyleChange() } }
    @Published var passthrough = false
    var annotations: [Annotation] = [] { didSet { onChange() } }
    var onChange: () -> Void = {}
    var onStyleChange: () -> Void = {}
}

/// Borderless panel that takes keyboard input without activating our app,
/// so the app underneath keeps looking focused.
private final class Panel: NSPanel {
    var keyable = true
    override var canBecomeKey: Bool { keyable }

    init(frame: CGRect, level: NSWindow.Level) {
        super.init(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        self.level = level
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
    }
}

private final class Canvas: NSView, NSTextViewDelegate {
    let model: Model
    let screenID: CGDirectDisplayID
    var onCancel: () -> Void = {}
    var commitAll: () -> Void = {}
    private var draft: Annotation? { didSet { needsDisplay = true } }
    private var editor: NSTextView?
    private var anchor = CGPoint.zero

    init(model: Model, screen: NSScreen) {
        self.model = model
        screenID = screen.displayID
        super.init(frame: CGRect(origin: .zero, size: screen.frame.size))
    }

    required init?(coder: NSCoder) { fatalError() }

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        model.annotations.filter { $0.screen == screenID }.forEach { $0.draw() }
        draft?.draw()
    }

    override func mouseDown(with event: NSEvent) {
        commitAll() // also a text still open on another screen
        window?.makeKey()
        window?.makeFirstResponder(self)
        let point = convert(event.locationInWindow, from: nil)
        if model.tool == .text {
            beginText(at: point)
        } else {
            draft = Annotation(tool: model.tool, points: [point], color: model.color, width: model.width, screen: screenID)
        }
    }

    override func mouseDragged(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        guard let tool = draft?.tool else { return }
        if tool == .pen || draft!.points.count == 1 {
            draft!.points.append(point)
        } else {
            draft!.points[1] = point
        }
    }

    override func mouseUp(with event: NSEvent) {
        // A click without drag is only meaningful for the pen (a dot).
        if var done = draft, done.points.count > 1 || done.tool == .pen {
            if done.points.count == 1 { done.points.append(done.points[0]) }
            model.annotations.append(done)
        }
        draft = nil
    }

    private func beginText(at point: CGPoint) {
        anchor = CGPoint(x: point.x, y: point.y + Annotation.textSize("", width: model.width).height / 2)
        let view = NSTextView(frame: .zero)
        view.delegate = self
        view.drawsBackground = false
        view.isRichText = false
        view.allowsUndo = true
        view.textContainerInset = .zero
        view.textContainer?.lineFragmentPadding = 0
        view.textContainer?.widthTracksTextView = false
        view.textContainer?.size = CGSize(width: 100_000, height: 100_000)
        view.isHorizontallyResizable = false
        view.isVerticallyResizable = false
        addSubview(view)
        editor = view
        styleEditor()
        window?.makeFirstResponder(view)
    }

    func styleEditor() {
        guard let editor else { return }
        let attributes = Annotation.textAttributes(color: model.color, width: model.width)
        editor.typingAttributes = attributes
        editor.textStorage?.setAttributes(attributes, range: NSRange(location: 0, length: editor.string.utf16.count))
        editor.insertionPointColor = model.color
        layoutEditor()
    }

    private func layoutEditor() {
        guard let editor else { return }
        let size = Annotation.textSize(editor.string, width: model.width)
        editor.frame = CGRect(x: anchor.x, y: anchor.y - size.height, width: size.width + 20, height: size.height)
    }

    func textDidChange(_ notification: Notification) { layoutEditor() }

    func textView(_ textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        switch selector {
        case #selector(NSResponder.cancelOperation(_:)):
            onCancel()
        case #selector(NSResponder.insertNewline(_:)):
            // ⇧↩ makes a new line, ↩ finishes the text.
            if NSApp.currentEvent?.modifierFlags.contains(.shift) == true { return false }
            commitText()
        default:
            return false
        }
        return true
    }

    func commitText() {
        guard let view = editor else { return }
        editor = nil
        let text = view.string
        view.removeFromSuperview()
        window?.makeFirstResponder(self)
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        model.annotations.append(Annotation(tool: .text, points: [anchor], color: model.color,
                                            width: model.width, text: text, screen: screenID))
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { return onCancel() } // Esc
        let key = event.charactersIgnoringModifiers?.lowercased()
        if event.modifierFlags.intersection([.command, .control, .option]).isEmpty,
           let tool = Tool.allCases.first(where: { $0.key == key }) {
            model.tool = tool
        }
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard event.modifierFlags.intersection([.command, .control, .option, .shift]) == .command,
              event.charactersIgnoringModifiers == "z" else { return super.performKeyEquivalent(with: event) }
        if let editor {
            editor.undoManager?.undo()
            layoutEditor()
        } else {
            _ = model.annotations.popLast()
        }
        return true
    }
}

private struct Toolbar: View {
    @ObservedObject var model: Model
    let pickColor: () -> Void
    let togglePassthrough: () -> Void

    private let colors: [NSColor] = [.systemRed, .systemYellow, .systemGreen, .systemBlue, .black, .white]

    var body: some View {
        HStack(spacing: 6) {
            ForEach(Tool.allCases, id: \.self) { tool in
                button(selected: model.tool == tool) { model.tool = tool } label: {
                    VStack(spacing: 1) {
                        Image(systemName: tool.symbol).font(.system(size: 15)).frame(height: 18)
                        Text(tool.key.uppercased()).font(.system(size: 9)).opacity(0.6)
                    }
                }
            }
            Divider().frame(height: 28)
            ForEach(colors, id: \.self) { color in
                Button { model.color = color } label: {
                    Circle().fill(Color(nsColor: color)).frame(width: 18, height: 18)
                        .overlay(Circle().stroke(.gray.opacity(0.6), lineWidth: 1))
                        .padding(3)
                        .overlay(Circle().stroke(Color.accentColor, lineWidth: model.color == color ? 2 : 0))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(color.accessibilityName)
            }
            Button(action: pickColor) {
                Circle().fill(AngularGradient(colors: [.red, .yellow, .green, .blue, .purple, .red], center: .center))
                    .frame(width: 18, height: 18)
                    .padding(3)
                    .overlay(Circle().stroke(Color.accentColor, lineWidth: colors.contains(model.color) ? 0 : 2))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Custom color")
            Divider().frame(height: 28)
            ForEach([CGFloat(1.5), 3, 6, 12], id: \.self) { width in
                button(selected: model.width == width) { model.width = width } label: {
                    Circle().frame(width: width + 2, height: width + 2)
                }
                .accessibilityLabel("Line width \(width.formatted())")
            }
            Divider().frame(height: 28)
            button(selected: model.passthrough, action: togglePassthrough) {
                VStack(spacing: 1) {
                    Image(systemName: "cursorarrow.rays").font(.system(size: 15)).frame(height: 18)
                    Text("⌥⌘K").font(.system(size: 9)).opacity(0.6)
                }
            }
            .accessibilityLabel("Click through")
        }
        .padding(8)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
        .fixedSize()
    }

    private func button(selected: Bool, action: @escaping () -> Void, @ViewBuilder label: () -> some View) -> some View {
        Button(action: action) {
            label()
                .frame(width: 32, height: 34)
                .background(selected ? Color.accentColor : .clear, in: RoundedRectangle(cornerRadius: 7))
                .foregroundStyle(selected ? Color.white : Color.primary)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private final class ClickThroughHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// One drawing session: a canvas per screen plus the floating toolbar.
final class Overlay: NSObject {
    let model = Model()
    private var panels: [Panel] = []
    private var toolbar: Panel!
    private var canvases: [Canvas] { panels.compactMap { $0.contentView as? Canvas } }

    init(onCancel: @escaping () -> Void) {
        super.init()
        for screen in NSScreen.screens {
            let panel = Panel(frame: screen.frame, level: .screenSaver)
            // Fully transparent pixels would let clicks fall through; 1 % is invisible but catches them.
            panel.backgroundColor = NSColor.black.withAlphaComponent(0.01)
            panel.ignoresMouseEvents = false
            let canvas = Canvas(model: model, screen: screen)
            canvas.onCancel = onCancel
            canvas.commitAll = { [unowned self] in commitText() }
            panel.contentView = canvas
            panel.orderFrontRegardless()
            panels.append(panel)
        }
        model.onChange = { [unowned self] in canvases.forEach { $0.needsDisplay = true } }
        model.onStyleChange = { [unowned self] in canvases.forEach { $0.styleEditor() } }

        let view = ClickThroughHostingView(rootView: Toolbar(
            model: model,
            pickColor: { [unowned self] in pickColor() },
            togglePassthrough: { [unowned self] in togglePassthrough() }))
        let size = view.fittingSize
        let visible = NSScreen.underMouse.visibleFrame
        toolbar = Panel(frame: CGRect(x: visible.midX - size.width / 2, y: visible.maxY - size.height - 8,
                                      width: size.width, height: size.height),
                        level: .init(NSWindow.Level.screenSaver.rawValue + 1))
        toolbar.keyable = false
        toolbar.isMovableByWindowBackground = true
        toolbar.contentView = view
        toolbar.orderFrontRegardless()
        focus()
    }

    private func focus() {
        let id = NSScreen.underMouse.displayID
        guard let panel = panels.first(where: { ($0.contentView as? Canvas)?.screenID == id }) else { return }
        panel.makeKey()
        panel.makeFirstResponder(panel.contentView)
    }

    func togglePassthrough() {
        commitText()
        model.passthrough.toggle()
        for panel in panels {
            panel.ignoresMouseEvents = model.passthrough
            if model.passthrough {
                // Re-ordering drops key status, so the keyboard goes back to the app underneath.
                panel.orderOut(nil)
                panel.orderFrontRegardless()
            }
        }
        if !model.passthrough { focus() }
    }

    func commitText() { canvases.forEach { $0.commitText() } }

    private func pickColor() {
        let picker = NSColorPanel.shared
        picker.styleMask.insert(.nonactivatingPanel)
        picker.level = .init(NSWindow.Level.screenSaver.rawValue + 2)
        picker.hidesOnDeactivate = false
        picker.setTarget(self)
        picker.setAction(#selector(colorPicked))
        picker.orderFrontRegardless()
    }

    @objc private func colorPicked(_ picker: NSColorPanel) { model.color = picker.color }

    func close() {
        if NSColorPanel.sharedColorPanelExists {
            NSColorPanel.shared.setTarget(nil)
            NSColorPanel.shared.orderOut(nil)
        }
        (panels + [toolbar]).forEach { $0.orderOut(nil) }
    }
}
