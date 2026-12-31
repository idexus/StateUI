// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A popover's view: what it holds, in the document's own popover over everything, under its anchor while it shows;
/// `onClosed` hears the user take it away - a click beside it, Escape.
/// Design: docs/design/platforms/web/pages.md#a-popover
@MainActor
final class WebPopoverView: WebLayoutView {
    var onClosed: (() -> Void)?

    /// Whether the program wants the popover shown: a closing while it does is the user's.
    private var wanted = false

    /// The item it was last shown with; nil for one a flag shows.
    private var item: ElementID?

    /// Whether the popover stands in the document, over everything.
    private var standing = false

    init() {
        super.init(tag: "div", arrangement: .single)
        attribute("class", "stateui-popover")
        attribute("popover", "auto")
        hear(.closed) { [weak self] in self?.closedByTheBrowser() }
    }

    /// Whether the popover of `item` went by the user's press, still on its way to be heard: wanted, yet closed in the page.
    /// One the press asked for in its place is another.
    private func isBeingDismissed(_ item: ElementID?) -> Bool {
        wanted && self.item == item && WebRelay.isClosedPopover(node)
    }

    /// Goes till the view it stands by is in sight, to come back with `item`.
    func wait(for item: ElementID?) {
        if !isBeingDismissed(item) { close() }
    }

    /// Shows the popover of `item`, or of a flag, under `anchor`'s view.
    /// Design: docs/design/platforms/web/pages.md#a-popover
    func show(_ item: ElementID?, by anchor: WebDOMView) {
        guard !isBeingDismissed(item) else { return }
        // Its own button, pressed while it stood open, asks for it again: the press closed it, and that is told anew.
        let pressedAgain = !wanted && self.item == item && WebRelay.pressClosed(node)
        (wanted, self.item) = (true, item)
        if pressedAgain { return WebRelay.tellClosed(node) }
        if !standing {
            WebRelay.insert(node, into: WebRelay.body, at: 0)
            standing = true
        }
        WebRelay.showPopover(node, under: anchor.node)
    }

    func close() {
        wanted = false
        WebRelay.hidePopover(node)
    }

    private func closedByTheBrowser() {
        guard wanted else { return }
        wanted = false
        onClosed?()
    }

    override func release() {
        close()
        onClosed = nil
        super.release()
    }
}
