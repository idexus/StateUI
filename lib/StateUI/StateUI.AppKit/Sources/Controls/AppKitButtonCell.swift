// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI

/// The cell of StateUI's AppKit button: its words and picture stand inside its padding and clear of the room kept at
/// its trailing edge for its menu's arrow, its bezel the whole button's; and it tells assistive technology how its
/// menu opens.
/// Design: docs/design/platforms/appkit/views.md#a-buttons-menu
@MainActor
final class AppKitButtonCell: NSButtonCell {
    /// The room kept at the trailing edge for a menu's arrow, in points.
    var arrowRoom: CGFloat = 0

    /// The room the tree keeps between the button's edges and what it shows, in points.
    var padding = NSEdgeInsetsZero {
        didSet { if !NSEdgeInsetsEqual(padding, oldValue) { controlView?.needsDisplay = true } }
    }

    /// The frame the button's words stand in while its box travels, in its coordinates: they are drawn where the
    /// button laid out at that frame draws them, cut to its inside. Design: docs/design/host/motion.md#words-on-the-way
    var wordsFrame: NSRect?

    override func drawTitle(_ title: NSAttributedString, withFrame frame: NSRect, in controlView: NSView) -> NSRect {
        guard let wordsFrame else { return super.drawTitle(title, withFrame: frame, in: controlView) }
        let bound = titleRect(forBounds: wordsFrame)
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSBezierPath(rect: drawingRect(forBounds: controlView.bounds)).addClip()
        return super.drawTitle(title, withFrame: NSRect(x: bound.minX, y: frame.minY, width: bound.width, height: frame.height), in: controlView)
    }

    /// `rect` inside the padding, without the room kept for the arrow.
    func clear(of rect: NSRect) -> NSRect {
        var inside = NSRect(
            x: rect.minX + padding.left, y: rect.minY + padding.top,
            width: max(0, rect.width - padding.left - padding.right),
            height: max(0, rect.height - padding.top - padding.bottom))
        guard arrowRoom > 0 else { return inside }
        inside.size.width = max(0, inside.width - arrowRoom)
        if controlView?.userInterfaceLayoutDirection == .rightToLeft { inside.origin.x += arrowRoom }
        return inside
    }

    override func titleRect(forBounds rect: NSRect) -> NSRect {
        super.titleRect(forBounds: clear(of: rect))
    }

    override func imageRect(forBounds rect: NSRect) -> NSRect {
        super.imageRect(forBounds: clear(of: rect))
    }

    /// A button whose click opens its menu is a menu button.
    override func accessibilityRole() -> NSAccessibility.Role? {
        (controlView as? AppKitButtonView)?.opening == .click ? .menuButton : super.accessibilityRole()
    }

    /// Assistive technology asks for a menu: the button's context menu where a held press opens it, as the other
    /// mouse button's - a split's own menu then reached by its arrow - else the menu the button holds, however it
    /// opens. AppKit's own answer is never asked of a button holding a menu: it pops a view's menu up late.
    /// Design: docs/design/platforms/appkit/views.md#a-buttons-menu
    override func accessibilityPerformShowMenu() -> Bool {
        guard let button = controlView as? AppKitButtonView else { return super.accessibilityPerformShowMenu() }
        if button.opensContextMenuHeld(), button.showContextMenu() { return true }
        guard button.opening != .none else { return super.accessibilityPerformShowMenu() }
        button.showMenu()
        return true
    }
}
#endif
