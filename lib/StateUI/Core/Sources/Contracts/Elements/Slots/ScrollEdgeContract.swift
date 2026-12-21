// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A view's word on how rows scrolling past some edges of its room show where a bar or an inset stands over them -
/// the nearest view naming an edge says it. It has no view of its own.
public enum ScrollEdgeContract: ElementContract {
    /// The node type the contract declares.
    public static let nodeType: NodeType = "ScrollEdge"

    /// Each host shows the edge as its platform draws one, where it draws one.
    public static let layer: ElementLayer = .adaptive

    /// The edges it names, the start and the end as its view lays out.
    public static let edges = ElementProperty<Self, SafeAreaEdges>("edges", layer: .stateUI, travels: false)

    /// How rows passing them show.
    public static let treatment = ElementProperty<Self, ScrollEdgeTreatment>("treatment", layer: .adaptive)

    /// The element's own members.
    public static let members: [any ContractMember] = [edges, treatment]
}
