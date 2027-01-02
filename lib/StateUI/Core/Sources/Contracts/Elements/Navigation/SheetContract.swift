// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Presents a page in a sheet while its binding is `true`. Attach the sheet to the view that presents it.
public enum SheetContract: ElementContract {
    /// The node type the contract declares.
    public static let nodeType: NodeType = "Sheet"

    /// Every base host presents it by its platform's conventions, keeping StateUI's state contract.
    public static let layer: ElementLayer = .adaptive

    /// The tiers it wears.
    public static let tiers: [any Tier.Type] = [PresentedElementContract.self]

    /// The element's own members.
    public static let members: [any ContractMember] = []
}
