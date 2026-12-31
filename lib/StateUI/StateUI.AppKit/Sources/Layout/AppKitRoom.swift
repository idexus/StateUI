// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A container whose size its place decides - a sidebar view's pane, a window's content - giving its child all of it.
/// The measurement climb stops below it: a change inside asks nothing around it.
@MainActor
protocol AppKitRoom: NSView {}

/// A room whose page's bars show their edges in views of the room's own: a window's content, a sidebar view's pane.
@MainActor
protocol AppKitBarredRoom: NSView {
    /// The insets of the arrangements it shows.
    var insets: AppKitArrangementInsets { get }

    /// Shows the edges `page`'s bars show now, where it is the page this room shows.
    /// Design: docs/design/host/layout.md#a-scrolling-boundary
    func showBarEdges(of page: MountedElement)
}

extension AppKitRoom {
    /// Lays `page` out and lets what reads a frame say where it stands, laying it out again where anything did:
    /// what a frame read changes is drawn in the frame that measured it.
    /// Design: docs/design/host/runtime.md#where-a-view-stands
    func layOutReporting(_ page: NSView?) {
        page?.layoutSubtreeIfNeeded()
        guard let content = window?.contentView as? AppKitWindowContentView, content.reportsLaidOut() else { return }
        page?.layoutSubtreeIfNeeded()
    }
}
#endif
