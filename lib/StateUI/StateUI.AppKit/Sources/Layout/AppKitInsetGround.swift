// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// What an inset's layer draws while content passes under it: a blur in the page's hue under the inset, as AppKit
/// draws none for a view of its own, and a line over it along a hard edge.
/// Design: docs/design/host/layout.md#a-scrolling-boundary
@MainActor
final class AppKitInsetGround {
    let blur = AppKitMaterialView(BottomViewPlace.blur, behindWindow: false)
    let line: NSBox = {
        let line = NSBox()
        line.boxType = .separator
        return line
    }()

    /// Stands as `ground` says in `window`; hidden for none.
    func show(_ ground: InsetGround?, in window: NSWindow?) {
        let line = ground.flatMap { $0.treatment == .hard ? $0.lineFrame : nil }
        blur.isHidden = ground == nil
        self.line.isHidden = line == nil
        if let ground { blur.frame = NSRect(placed: ground.frame) }
        if let line { self.line.frame = NSRect(placed: line) }
        blur.tint(with: ground?.hue, in: window)
    }
}
#endif
