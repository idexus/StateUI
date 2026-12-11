// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A view a page scrolls by - a ScrollView's, an ItemsView's: kept clear of a panel's header over it, and where it
/// stands and the farthest it stands, told as that changes, so a bottom view beside the page follows its rows.
/// Design: docs/design/host/layout.md#a-bar-at-the-foot
@MainActor
protocol WinUIPageScroller: AnyObject {
    /// Keeps `clearance` clear of what stands over it: its first rows scroll out from under it.
    func keepClear(_ clearance: Clearance)

    var standing: (offset: Point, reach: Point) { get }

    var standingChanged: (() -> Void)? { get set }
}

extension WinUIScrollView: WinUIPageScroller {}
