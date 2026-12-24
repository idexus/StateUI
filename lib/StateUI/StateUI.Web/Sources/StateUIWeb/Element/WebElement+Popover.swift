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
        guard let anchor = element.presenter?.web.view else { return }
        // In another popover its anchor stands in no page until that one shows.
        if let around = element.parent?.enclosing(type: .popover), (around.web.view as? WebPopoverView)?.isOpen != true {
            return element.waitForItsWindow()
        }
        // A sheet it comes with stands no dialog yet, whose own it is once it does.
        if let sheet = element.enclosing(type: .sheet), sheet.children.first?.placed.flatMap({
            host?.roster.controller(of: element)?.presents($0)
        }) != true {
            return element.waitForItsWindow()
        }
        popover.onClosed = { [weak self] in self?.popoverClosed() }
        popover.show(by: anchor)
    }

    /// The user took the popover away (`reportDismissed`).
    private func popoverClosed() {
        guard let host else { return }
        element.reportDismissed(in: host.runtime)
    }
}
