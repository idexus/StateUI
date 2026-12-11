// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A button's own box - its fill, outline and shape, the fill fainter under the pointer and fainter still pressed -
/// painted on the button it stands for, a `Button`'s and a toggle's button alike: on its layer, or drawn by the button
/// where a layer's corners cannot draw it, an oval. A box painting nothing leaves the platform's bezel standing.
/// Design: docs/design/host/layout.md#a-box
@MainActor
final class AppKitButtonBox {
    /// The button the box is painted on.
    weak var button: NSButton?

    /// Whether the button has no bezel of the platform's - a link's form: a box painting nothing leaves it bare.
    var bare = false

    /// The shape the box follows: a layer's corners round a rectangle, the button draws an oval itself.
    private(set) var shape = BoxShape.rectangle

    /// The button's own fill, where it is given one, which the user's reach makes fainter.
    private(set) var fill: NSColor?

    /// The button's own outline, its color and width, where it is given one.
    private(set) var outline: (color: NSColor, width: CGFloat)?

    /// The share of its opacity the fill keeps: all of it, less under the pointer, less still pressed.
    var reach = 1.0 {
        didSet { if reach != oldValue { paint() } }
    }

    private var reachedFill: NSColor? {
        fill.map { $0.withAlphaComponent($0.alphaComponent * reach) }
    }

    /// Whether the box paints anything of its own: where it paints neither a fill nor an outline the bezel stands.
    var paints: Bool { fill != nil || outline != nil }

    /// Writes the box - its fill, its outline and the shape both follow - and paints it.
    func set(fill: NSColor?, outline: (color: NSColor, width: CGFloat)?, shape: BoxShape) {
        self.shape = shape
        self.fill = fill
        self.outline = outline
        guard let button else { return }
        button.wantsLayer = fill != nil || outline != nil || shape != .rectangle
        button.isBordered = !paints && !bare
        paint()
    }

    /// Paints the box on the layer - its fill, outline and corners - or, for an oval, which a layer's corners cannot
    /// draw, asks for the button to draw it.
    func paint() {
        guard let button, let layer = button.layer else { return }
        let oval = shape == .ellipse
        layer.backgroundColor = oval ? nil : reachedFill?.cgColor
        layer.borderColor = oval ? nil : outline?.color.cgColor
        layer.borderWidth = oval ? 0 : outline?.width ?? 0
        layer.cornerRadius = oval ? 0 : shape.cornerRadius(in: button.bounds)
        if oval { button.needsDisplay = true }
    }

    /// Draws an oval box within `bounds`, which the layer cannot: the button asks as it draws, before its face.
    func drawOval(in bounds: NSRect) {
        guard shape == .ellipse else { return }
        let inset = (outline?.width ?? 0) / 2
        let oval = NSBezierPath(ovalIn: bounds.insetBy(dx: inset, dy: inset))
        reachedFill?.setFill()
        if reachedFill != nil { oval.fill() }
        if let outline {
            outline.color.setStroke()
            oval.lineWidth = outline.width
            oval.stroke()
        }
    }

    /// The pointer came over the button: its fill fainter, where the button can be pressed.
    func pointerEntered(enabled: Bool) {
        guard enabled else { return }
        reach = PressedFillArithmetic.underPointer
    }

    /// The pointer left the button: its fill whole again.
    func pointerLeft() {
        reach = 1
    }
}

#endif
