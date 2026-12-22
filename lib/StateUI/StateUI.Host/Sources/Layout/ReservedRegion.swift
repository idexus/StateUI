// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// A part of a room the platform keeps for itself, the same on every host: a division between two usable parts -
/// a fold's line - or something standing over it - a hinge, a camera; in the coordinates of the space holding it.
/// Design: docs/design/host/layout.md#the-contents-room
@_spi(Host) public struct ReservedRegion: Equatable, Sendable {
    /// What the platform keeps it for.
    public enum Kind: Equatable, Sendable {
        /// It divides two usable parts, hiding nothing.
        case division
        /// It stands over the room, hiding what is under it.
        case occlusion
    }

    /// What it is kept for.
    public var kind: Kind
    /// Where it stands.
    public var frame: Rect

    /// A region of `kind` standing at `frame`.
    public init(kind: Kind, frame: Rect) {
        (self.kind, self.frame) = (kind, frame)
    }
}
