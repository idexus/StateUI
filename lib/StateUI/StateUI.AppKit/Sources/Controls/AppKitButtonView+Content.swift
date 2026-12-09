// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A button holding content stands it in one layout inside its bezel, in the room a push button keeps round its
/// words and inside the tree's padding, and is as large as the two ask.
/// Design: docs/design/platforms/appkit/views.md#a-buttons-content
extension AppKitButtonView {
    /// The room AppKit's push button keeps between its edges and its words, on each side.
    static let bezelRoom: NSSize = {
        let reference = NSButton(title: "Push", target: nil, action: nil)
        reference.bezelStyle = .push
        let words = reference.attributedTitle.size()
        let whole = reference.fittingSize
        return NSSize(width: max(0, (whole.width - words.width) / 2), height: max(0, (whole.height - words.height) / 2))
    }()

    /// Stands `item` as the button's content; nil stands none.
    func setContent(_ item: AppKitLayoutChild?) {
        guard let contentLayout else { return }
        contentLayout.setItem(item)
        invalidateIntrinsicContentSize()
        needsLayout = true
    }

    /// The button's words stand nowhere: they name it to assistive technology by the host layer's rule for words
    /// out of sight.
    func standNoWords() {
        title = ""
    }

    /// The room the bezel keeps round the content: a button drawing a box of its own takes no bezel, and its
    /// content reaches its padding.
    private var bezel: NSSize {
        isBordered ? Self.bezelRoom : .zero
    }

    /// The room between the button's edges and its content: the tree's padding, the bezel's own room and, at the
    /// trailing edge, its menu's arrow's.
    private var contentRoom: (across: CGFloat, down: CGFloat) {
        let cell = cell as? AppKitButtonCell
        let padding = cell?.padding ?? NSEdgeInsetsZero
        return (padding.left + padding.right + 2 * bezel.width + (cell?.arrowRoom ?? 0),
                padding.top + padding.bottom + 2 * bezel.height)
    }

    /// The size the button's content and the room round it ask, `width` wide where one is offered; nil for a button
    /// of words.
    func contentSize(width: CGFloat?) -> NSSize? {
        guard let contentLayout else { return nil }
        let room = contentRoom
        let content = contentLayout.fittingContentSize(width: width.map { max(0, $0 - room.across) })
        return NSSize(width: content.width + room.across, height: content.height + room.down)
    }

    /// Stands the content inside the padding and the bezel's room, clear of the arrow.
    func placeContent() {
        guard let contentLayout, let cell = cell as? AppKitButtonCell else { return }
        contentLayout.frame = cell.clear(of: bounds).insetBy(dx: bezel.width, dy: bezel.height)
    }

    /// The hand on its content is the button's: only a part of its own - a split's arrow - takes a press itself.
    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let hit = super.hitTest(point) else { return nil }
        guard let contentLayout, hit === contentLayout || hit.isDescendant(of: contentLayout) else { return hit }
        return self
    }
}
#endif
