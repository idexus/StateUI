// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The strip as a toolbar standing in content: a view a layout measures and places, wearing the look it is given.
/// Design: docs/design/platforms/appkit/runtime.md#a-toolbar-standing-in-content
extension AppKitBottomToolbar: AppKitWidthConstrainedMeasuring {
    /// What the strip asks of a layout (`ToolbarRoom`): the width offered by its own height, its controls' width
    /// where none is offered. Holding nothing it is hidden by the host layer's rule, and asked nothing.
    func fittingContentSize(width: CGFloat?) -> NSSize {
        let controls = runs.map(\.fittingSize.width).reduce(0, +)
        let natural = Size(width: Double(controls) + 3 * Self.inset, height: preferredHeight)
        let asked = ToolbarRoom.size(offered: width.map { Double($0) }, natural: natural)
        return NSSize(width: asked.width, height: asked.height)
    }

    /// The strip's background is independent of the look behind each group.
    func wear(ground: MemberValue?) {
        self.ground = AppKitBrush(ground)
    }

    /// What a test reads: the brush its ground is painted with.
    var groundForTesting: AppKitBrush { ground }
}
#endif
