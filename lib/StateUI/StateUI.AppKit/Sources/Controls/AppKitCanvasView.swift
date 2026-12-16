// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A Canvas: its drawing replayed in order - the instructions and the settings the host layer reads
/// (`CanvasInstruction`, `CanvasSettings`), its arcs the host layer's curves - within its own frame.
@MainActor
final class AppKitCanvasView: AppKitPanelView {
    private var instructions: [CanvasInstruction] = []

    override var isFlipped: Bool { true }
    override var intrinsicContentSize: NSSize { .zero }

    /// The drawing, as its contract declares it; none draws nothing.
    func apply(_ drawing: [DrawCommand]?) {
        instructions = CanvasInstruction.instructions(drawing)
        needsDisplay = true
    }

    /// The whole of the view under a transform, which AppKit leaves out of what it takes for visible.
    override var visibleRect: NSRect { drawnRect(visible: super.visibleRect) }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard let context = NSGraphicsContext.current else { return }

        // A canvas draws inside its own frame: a view is not clipped to its
        // bounds, so an instruction reaching past the edge would paint over
        // the views beside it.
        bounds.clip()

        CanvasSettings.replay(
            instructions, save: { NSGraphicsContext.saveGraphicsState() },
            restore: { NSGraphicsContext.restoreGraphicsState() },
            draw: { instruction, settings in draw(instruction, settings: settings, in: context.cgContext) })
    }

    private func draw(_ instruction: CanvasInstruction, settings: CanvasSettings, in context: CGContext) {
        switch instruction {
        case .strokeLine(let from, let to):
            let path = NSBezierPath()
            path.move(to: NSPoint(x: from.x, y: from.y))
            path.line(to: NSPoint(x: to.x, y: to.y))
            stroke(path, settings)
        case .strokeRectangle(let room): stroke(NSBezierPath(rect: Self.rect(room)), settings)
        case .strokeRoundedRectangle(let room, let radius): stroke(Self.rounded(room, radius), settings)
        case .strokeEllipse(let room): stroke(NSBezierPath(ovalIn: Self.rect(room)), settings)
        case .strokeArc(let room, let start, let end, let clockwise, let closed):
            stroke(Self.path(CanvasArithmetic.arc(
                in: room, start: start, end: end, clockwise: clockwise, closed: closed, wedge: false)), settings)
        case .strokePath(let curves): stroke(Self.path(curves), settings)
        case .fillRectangle(let room): fill(NSBezierPath(rect: Self.rect(room)), settings)
        case .fillRoundedRectangle(let room, let radius): fill(Self.rounded(room, radius), settings)
        case .fillEllipse(let room): fill(NSBezierPath(ovalIn: Self.rect(room)), settings)
        case .fillArc(let room, let start, let end, let clockwise):
            fill(Self.path(CanvasArithmetic.arc(
                in: room, start: start, end: end, clockwise: clockwise, closed: true, wedge: true)), settings)
        case .fillPath(let curves):
            let path = Self.path(curves)
            path.windingRule = .nonZero
            fill(path, settings)
        case .text(let text, let room, let across, let down):
            draw(text: text, in: Self.rect(room), horizontal: across, vertical: down, settings: settings)
        case .translate(let x, let y): context.translateBy(x: x, y: y)
        case .rotate(let degrees): context.rotate(by: degrees * .pi / 180)
        case .scale(let x, let y): context.scaleBy(x: x, y: y)
        default: break
        }
    }

    var instructionsForTesting: [CanvasInstruction] { instructions }

    private static func rect(_ room: Rect) -> NSRect {
        NSRect(x: room.x, y: room.y, width: room.width, height: room.height)
    }

    private static func rounded(_ room: Rect, _ radius: Double) -> NSBezierPath {
        NSBezierPath(roundedRect: rect(room), xRadius: radius, yRadius: radius)
    }

    /// The path the host layer's curves draw.
    private static func path(_ commands: [HostArclessCommand]) -> NSBezierPath {
        let path = NSBezierPath()
        func point(_ point: Point) -> NSPoint { NSPoint(x: point.x, y: point.y) }
        for curve in commands {
            switch curve {
            case .move(let to): path.move(to: point(to))
            case .line(let to): path.line(to: point(to))
            case .cubic(let first, let second, let end):
                path.curve(to: point(end), controlPoint1: point(first), controlPoint2: point(second))
            case .quadratic(let control, let end):
                let from = path.isEmpty ? point(control) : path.currentPoint
                let first = NSPoint(x: from.x + 2 / 3 * (control.x - from.x), y: from.y + 2 / 3 * (control.y - from.y))
                let second = NSPoint(x: end.x + 2 / 3 * (control.x - end.x), y: end.y + 2 / 3 * (control.y - end.y))
                path.curve(to: point(end), controlPoint1: first, controlPoint2: second)
            case .close: path.close()
            }
        }
        return path
    }

    private static func color(_ value: MemberValue, _ settings: CanvasSettings) -> NSColor? {
        nsColor(value).map { $0.withAlphaComponent($0.alphaComponent * settings.alpha) }
    }

    private func stroke(_ path: NSBezierPath, _ settings: CanvasSettings) {
        guard settings.lineWidth > 0, let color = Self.color(settings.stroke, settings) else { return }
        color.setStroke()
        path.lineWidth = settings.lineWidth
        path.stroke()
    }

    private func fill(_ path: NSBezierPath, _ settings: CanvasSettings) {
        guard let color = Self.color(settings.fill, settings) else { return }
        color.setFill()
        path.fill()
    }

    private func draw(
        text: String, in rectangle: NSRect, horizontal: TextAlignment, vertical: VerticalTextAlignment, settings: CanvasSettings
    ) {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = NSTextAlignment(CanvasArithmetic.wordsSide(horizontal))
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: settings.fontSize ?? NSFont.systemFontSize),
            .foregroundColor: Self.color(settings.text, settings) ?? .black,
            .paragraphStyle: paragraph,
        ]
        let measured = (text as NSString).boundingRect(
            with: rectangle.size,
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: attributes)
        let y = CanvasArithmetic.wordsTop(height: measured.height, in: rectangle.placed, down: vertical)

        NSGraphicsContext.saveGraphicsState()
        NSBezierPath(rect: rectangle).addClip()
        (text as NSString).draw(
            in: NSRect(x: rectangle.minX, y: y, width: rectangle.width, height: measured.height),
            withAttributes: attributes)
        NSGraphicsContext.restoreGraphicsState()
    }
}

#endif
