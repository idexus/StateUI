// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A view content scrolls by - a ScrollView's, an ItemsView's - kept clear of a panel's header over it.
/// Design: docs/design/host/layout.md#the-safe-area
@MainActor
protocol WebPageScroller: InsetScroller {
    var standingChanged: (() -> Void)? { get set }

    /// Pads its document by `depths`, what stands over its page on each edge it runs under.
    func runUnder(_ depths: WebPageDepths)
}

extension WebPageScroller where Self: WebDOMView {
    var standing: (offset: Point, reach: Point) { (WebElement.standing(self), WebElement.reach(self)) }
}

extension WebScrollView: WebPageScroller {}
extension WebItemsView: WebPageScroller {}
