import AppKit

enum Tool: CaseIterable {
    case pen, arrow, line, rect, ellipse, text

    var key: String {
        switch self {
        case .pen: "p"
        case .arrow: "a"
        case .line: "l"
        case .rect: "r"
        case .ellipse: "e"
        case .text: "t"
        }
    }

    var symbol: String {
        switch self {
        case .pen: "pencil.tip"
        case .arrow: "arrow.up.right"
        case .line: "line.diagonal"
        case .rect: "rectangle"
        case .ellipse: "circle"
        case .text: "textformat"
        }
    }
}

/// One annotation. Points are screen-local, origin bottom-left, in points (not pixels).
/// `.text` uses only the first point: the top-left corner of the text.
struct Annotation {
    var tool: Tool
    var points: [CGPoint]
    var color: NSColor
    var width: CGFloat
    var text = ""
    var screen: CGDirectDisplayID = 0

    static func textAttributes(color: NSColor, width: CGFloat) -> [NSAttributedString.Key: Any] {
        [.font: NSFont.systemFont(ofSize: width * 4 + 8, weight: .semibold), .foregroundColor: color]
    }

    static func textSize(_ text: String, width: CGFloat) -> CGSize {
        // A trailing newline needs a glyph to count as a line.
        let measured = text.isEmpty || text.hasSuffix("\n") ? text + " " : text
        let size = (measured as NSString).size(withAttributes: textAttributes(color: .black, width: width))
        return CGSize(width: ceil(size.width), height: ceil(size.height))
    }

    func draw() {
        guard let start = points.first, let end = points.last else { return }
        let box = CGRect(x: min(start.x, end.x), y: min(start.y, end.y),
                         width: abs(end.x - start.x), height: abs(end.y - start.y))
        color.set()
        let path = NSBezierPath()
        path.lineWidth = width
        path.lineCapStyle = .round
        path.lineJoinStyle = .round

        switch tool {
        case .pen:
            path.move(to: start)
            points.forEach { path.line(to: $0) }
        case .line:
            path.move(to: start)
            path.line(to: end)
        case .arrow:
            let angle = atan2(end.y - start.y, end.x - start.x)
            let length = min(width * 3 + 8, hypot(end.x - start.x, end.y - start.y))
            func back(_ offset: CGFloat, _ distance: CGFloat) -> CGPoint {
                CGPoint(x: end.x - distance * cos(angle + offset), y: end.y - distance * sin(angle + offset))
            }
            path.move(to: start)
            path.line(to: back(0, length * 0.7)) // stop inside the head so the tip stays sharp
            let head = NSBezierPath()
            head.move(to: end)
            head.line(to: back(.pi / 7, length))
            head.line(to: back(-.pi / 7, length))
            head.close()
            head.fill()
        case .rect:
            path.appendRect(box)
        case .ellipse:
            path.appendOval(in: box)
        case .text:
            let size = Self.textSize(text, width: width)
            (text as NSString).draw(
                with: CGRect(x: start.x, y: start.y - size.height, width: size.width + 2, height: size.height),
                options: .usesLineFragmentOrigin,
                attributes: Self.textAttributes(color: color, width: width))
            return
        }
        path.stroke()
    }
}
