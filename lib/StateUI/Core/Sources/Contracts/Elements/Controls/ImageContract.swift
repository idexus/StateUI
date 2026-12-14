// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A picture: a file of the application's by name, an icon of the platform's own, or an encoded picture's bytes.
public enum ImageContract: ElementContract {
    /// The node type the contract declares.
    public static let nodeType: NodeType = "Image"

    /// Every base host presents it with its native control.
    public static let layer: ElementLayer = .native

    /// An image is a view whose picture is fitted, an icon of the platform's drawn in its tint.
    public static let tiers: [any Tier.Type] = [ViewContract.self, ContentModeElementContract.self, TintElementContract.self]

    /// Whether an animated picture runs its frames; unwritten, it runs.
    public static let isAnimating = ElementProperty<Self, Bool>("isAnimating", layer: .native)

    /// The picture shown.
    public static let source = ElementProperty<Self, ImageSource>("source", layer: .native)

    /// The element's own members.
    public static let members: [any ContractMember] = [isAnimating, source]
}
