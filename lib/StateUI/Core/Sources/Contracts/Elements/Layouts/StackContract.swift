// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A stack places its children along one axis. `HStack` creates a `Stack(.horizontal)`
/// in reading order, and `VStack` creates a `Stack(.vertical)` from top to bottom.
public enum StackContract: ElementContract {
    /// The node type this contract declares.
    public static let nodeType: NodeType = "Stack"

    /// Each platform presents the stack through its toolkit.
    public static let layer: ElementLayer = .native

    /// The tier that defines stack placement.
    public static let tiers: [any Tier.Type] = [StackElementContract.self, PaddingElementContract.self]

    /// The axis along which consecutive children are placed.
    public static let orientation = ElementProperty<Self, Orientation>("orientation", layer: .native)

    /// The element's own members.
    public static let members: [any ContractMember] = [orientation]
}
