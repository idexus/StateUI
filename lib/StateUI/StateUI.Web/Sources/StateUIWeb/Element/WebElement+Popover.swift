// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A popover element: the document's popover under its anchor's view while it asks to show
/// (`MountedElement.asksToShow`).
/// Design: docs/design/host/pages.md#a-popover
extension WebElement {
    func configurePopover() {
        guard type == .popover, let popover = view as? WebPopoverView else { return }
        guard element.asksToShow else { return popover.close() }
        guard let presenter = element.presenter, let anchor = presenter.web.view else { return }
        // One a flag shows has one content whatever branch it stands on; one an item shows is named by the item.
        let item = element.driven[.isPresented] == nil ? element.children.first?.id : nil
        // Its anchor is where the user meets it: on the page shown, and drawn - made and put in the page, its sheet's dialog
        // or the popover around it open. One already shown goes till it is again.
        guard presenter.standsInSight, WebRelay.isLaidOut(anchor.node) else {
            popover.wait(for: item)
            return element.waitForItsWindow()
        }
        host?.popoverShows(self)
        popover.onClosed = { [weak self] in self?.popoverClosed() }
        popover.show(item, by: anchor)
    }

    /// Whether the page this popover stands on is covered, or its tab another now, while it still shows.
    var popoverLostItsPage: Bool {
        element.asksToShow && element.presenter?.standsInSight == false
    }

    /// The user took the popover away (`reportDismissed`).
    private func popoverClosed() {
        guard let host else { return }
        element.reportDismissed(in: host.runtime)
    }
}
