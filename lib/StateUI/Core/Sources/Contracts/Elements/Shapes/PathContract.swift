// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A figure drawn from a sequence of lines and curves.
public enum PathContract: ElementContract {
    /// The node type the contract declares.
    public static let nodeType: NodeType = "Path"

    /// StateUI decides its geometry, its arrangement or its composition; a host
    /// draws what was decided.
    public static let layer: ElementLayer = .stateUI

    /// A path is a shape.
    public static let tiers: [any Tier.Type] = [FilledShapeContract.self, CorneredShapeContract.self]

    /// The outline in its own coordinates.
    public static let geometry = ElementProperty<Self, PathGeometry>("geometry", layer: .stateUI, moves: .shape)

    /// The element's own members.
    public static let members: [any ContractMember] = [geometry]
}
