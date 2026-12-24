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

    /// The content it was last shown with, by its mount: another value's is another.
    private var content: UInt64?

    /// Whether the popover stands in the document, over everything.
    private var standing = false

    init() {
        super.init(tag: "div", arrangement: .single)
        attribute("class", "stateui-popover")
        attribute("popover", "auto")
        hear(.closed) { [weak self] in self?.closedByTheBrowser() }
    }

    /// Shows the popover holding `content` under `anchor`'s view.
    /// Design: docs/design/platforms/web/pages.md#a-popover
    func show(_ content: UInt64?, by anchor: WebDOMView) {
        // Wanted, yet closed in the page: it went by the user's press, still on its way to be heard - unless that press
        // asked for another value, which shows in its place.
        guard !wanted || self.content != content || !WebRelay.isClosedPopover(node) else { return }
        (wanted, self.content) = (true, content)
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
