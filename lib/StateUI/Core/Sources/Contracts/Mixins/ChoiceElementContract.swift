// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What one value chosen out of a list holds and reports: a picker's, and a picker's options in a menu.
public enum ChoiceElementContract: Tier {
    /// The tier's own name.
    public static let name = "ChoiceElement"

    /// The list to choose from, in the order it is offered.
    public static let options = ElementProperty<Self, [String]>("options", layer: .structure, cleared: false)

    /// The picture each option shows with its words, in the options' order, nothing for one of words alone; none where
    /// every one is.
    public static let icons = ElementProperty<Self, [ImageSource?]>("icons", layer: .adaptive)

    /// A number raised each time the values behind the options move, whatever their captions say: a row made under another
    /// number stands for nothing.
    @_spi(Host) public static let optionsVersion = ElementProperty<Self, Int>(
        "optionsVersion", layer: .structure, travels: false, cleared: false)

    /// Which item is selected, counted from zero; -1 for none.
    public static let selectedIndex = ElementProperty<Self, Int>(
        "selectedIndex", layer: .native, travels: false, cleared: false)

    /// The user changed the selection, to the index it carries.
    public static let selectedIndexChanged = ElementEvent<Self, Int>("selectedIndexChanged", layer: .native)

    /// The tier's own members.
    public static let members: [any ContractMember] = [icons, options, optionsVersion, selectedIndex, selectedIndexChanged]
}
