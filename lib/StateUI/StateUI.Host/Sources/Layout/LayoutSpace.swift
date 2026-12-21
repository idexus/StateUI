// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// The room a view lays its content in, as the view holding it hands it on, the same on every host: where its
/// content may draw, what stands clear of everything over it, and how far the ground of an inset at an edge may reach.
/// Design: docs/design/host/layout.md#the-contents-room
@_spi(Host) public struct LayoutSpace: Equatable, Sendable {
    /// Where the content may draw.
    public var whole: Rect
    /// What stands clear of everything over the room: its bars, a notch, the keyboard.
    public var safe: Rect
    /// How far an inset's ground may reach, as the toolkit's bars allow.
    public var ground: Rect

    /// A space drawing in `whole`, clear in `safe`, its insets' ground reaching to `ground`.
    public init(whole: Rect, safe: Rect, ground: Rect) {
        (self.whole, self.safe, self.ground) = (whole, safe, ground)
    }
}
