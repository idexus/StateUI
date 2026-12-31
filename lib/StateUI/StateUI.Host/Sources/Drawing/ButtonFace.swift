// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// Whose face a button stands in - a button's, a toggle's button's - alike on every host: the platform's own, its bezel
/// or its theme's background, where the tree paints it neither a background nor an outline; else the box the tree
/// paints. A toggle's button wears the platform's accent while on - its tint - on the platform's face alone: a painted
/// face keeps what the tree paints, on or off.
/// Design: docs/design/host/layout.md#a-box
@_spi(Host) public struct ButtonFace: Equatable, Sendable {
    /// Whether the platform's own face stands.
    public let isPlatforms: Bool

    /// The face of a button the tree paints `background` and an outline in `stroke` - either nil where it says none.
    public init(background: MemberValue?, stroke: MemberValue?) {
        isPlatforms = background == nil && stroke == nil
    }

    /// Whether a toggle's button standing on wears the platform's accent - its tint.
    public var wearsAccentWhileOn: Bool { isPlatforms }
}
