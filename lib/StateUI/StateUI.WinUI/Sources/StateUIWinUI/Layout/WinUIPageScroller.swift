// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A view a page scrolls by - a ScrollView's, an ItemsView's: kept clear of a panel's header over it, and where it
/// stands and the farthest it stands, told as that changes, so the edges over the page follow its rows.
/// Design: docs/design/host/layout.md#a-scrollers-end
@MainActor
protocol WinUIPageScroller: InsetScroller {
    var standing: (offset: Point, reach: Point) { get }

}

extension WinUIScrollView: WinUIPageScroller {}
