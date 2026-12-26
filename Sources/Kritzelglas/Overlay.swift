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

/// Highlights on hover, shrinks a little while pressed.
private struct BarButtonStyle: ButtonStyle {
    @State private var hovering = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(.primary.opacity(hovering ? 0.1 : 0), in: RoundedRectangle(cornerRadius: 10))
            .contentShape(Rectangle())
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
            .animation(.easeOut(duration: 0.12), value: hovering)
            .onHover { hovering = $0 }
    }
}

private extension View {
    /// Liquid Glass where macOS has it, frosted material before.
    @ViewBuilder func glassBar() -> some View {
        if #available(macOS 26, *) {
            glassEffect(.regular, in: .rect(cornerRadius: 18))
        } else {
            background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
                .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(.white.opacity(0.18)))
                .shadow(color: .black.opacity(0.25), radius: 8, y: 3)
        }
    }
}

private struct Toolbar: View {
    /// Room for the shadow around the bar.
    static let margin: CGFloat = 14

    @ObservedObject var model: Model
    let pickColor: () -> Void
    let togglePassthrough: () -> Void
    @Namespace private var selection
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let colors: [NSColor] = [.systemRed, .systemYellow, .systemGreen, .systemBlue, .black, .white]

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 2) {
                ForEach(Tool.allCases, id: \.self) { tool in
                    button(selected: model.tool == tool, group: "tool") { model.tool = tool } label: {
                        symbol(tool.symbol, key: tool.key.uppercased())
                    }
                }
            }
            separator
            HStack(spacing: 3) {
                ForEach(colors, id: \.self) { color in
                    swatch(Color(nsColor: color), selected: model.color == color) { model.color = color }
                        .accessibilityLabel(color.accessibilityName)
                }
                swatch(AngularGradient(colors: [.red, .yellow, .green, .blue, .purple, .red], center: .center),
                       selected: !colors.contains(model.color), action: pickColor)
                    .accessibilityLabel("Custom color")
            }
            separator
            HStack(spacing: 2) {
                ForEach([CGFloat(1.5), 3, 6, 12], id: \.self) { width in
                    button(selected: model.width == width, group: "width") { model.width = width } label: {
                        Circle().frame(width: width + 3, height: width + 3)
                    }
                    .accessibilityLabel("Line width \(width.formatted())")
                }
            }
            separator
            button(selected: model.passthrough, group: "passthrough", action: togglePassthrough) {
                symbol("cursorarrow.rays", key: "⌥⌘K")
            }
            .accessibilityLabel("Click through")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .glassBar()
        .padding(Self.margin)
        .fixedSize()
        .animation(reduceMotion ? nil : .spring(duration: 0.28, bounce: 0.2), value: model.tool)
        .animation(reduceMotion ? nil : .spring(duration: 0.28, bounce: 0.2), value: model.width)
        .animation(reduceMotion ? nil : .spring(duration: 0.28, bounce: 0.2), value: model.color)
    }

    private var separator: some View {
        Capsule().fill(.primary.opacity(0.15)).frame(width: 1, height: 26)
    }

    private func symbol(_ name: String, key: String) -> some View {
        VStack(spacing: 2) {
            Image(systemName: name).font(.system(size: 15, weight: .medium)).frame(height: 18)
            Text(key).font(.system(size: 9, weight: .medium, design: .rounded)).opacity(0.6)
        }
    }

    private func swatch(_ fill: some ShapeStyle, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Circle().fill(fill)
                .overlay(Circle().strokeBorder(.primary.opacity(0.2), lineWidth: 1))
                .frame(width: selected ? 16 : 20, height: selected ? 16 : 20)
                .frame(width: 26, height: 26)
                .overlay(Circle().strokeBorder(.primary.opacity(selected ? 0.85 : 0), lineWidth: 2))
        }
        .buttonStyle(BarButtonStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func button(selected: Bool, group: String, action: @escaping () -> Void,
                        @ViewBuilder label: () -> some View) -> some View {
        Button(action: action) {
            label()
                .foregroundStyle(selected ? Color.white : Color.primary)
                .frame(width: 36, height: 38)
                .background {
                    // The highlight slides from one button of the group to the next.
                    if selected {
                        RoundedRectangle(cornerRadius: 10).fill(Color.brand.gradient)
                            .matchedGeometryEffect(id: group, in: selection)
                    }
                }
        }
        .buttonStyle(BarButtonStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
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
        toolbar = Panel(frame: CGRect(x: visible.midX - size.width / 2, y: visible.maxY - size.height - 8 + Toolbar.margin,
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
