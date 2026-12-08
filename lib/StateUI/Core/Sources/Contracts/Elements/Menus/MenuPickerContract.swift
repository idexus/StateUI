// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A picker's options standing in a menu: one group of rows, the selected one checked, with no view of its own.
public enum MenuPickerContract: ElementContract {
    /// The node type the contract declares.
    public static let nodeType: NodeType = "MenuPicker"

    /// It carries structure, not a platform control of its own.
    public static let layer: ElementLayer = .structure

    /// A menu's choice is chosen, can be out of reach and is found by automation.
    public static let tiers: [any Tier.Type] = [
        AutomationElementContract.self, EnabledElementContract.self, ChoiceElementContract.self,
    ]

    /// A number raised each time the values behind the options move, whatever their captions say: a row chosen from
    /// the menu made under another number stands for nothing.
    @_spi(Host) public static let optionsVersion = ElementProperty<Self, Int>(
        "optionsVersion", layer: .structure, travels: false, cleared: false)

    /// The element's own members.
    public static let members: [any ContractMember] = [optionsVersion]
}
