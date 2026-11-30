// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A container whose size its place decides - a sidebar view's pane, a window's content - giving its child all of it.
///
/// A change inside a room is laid out inside it: the measurement climb stops
/// below the room, and nothing around it - a sidebar view item's glass container
/// included - is asked.
@MainActor
protocol AppKitRoom: NSView {}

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
