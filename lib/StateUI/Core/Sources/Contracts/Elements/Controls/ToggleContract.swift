// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// An on/off setting among views, in the form its `kind` says.
public enum ToggleContract: ElementContract {
    /// The node type the contract declares.
    public static let nodeType: NodeType = "Toggle"

    /// Every base host presents each form by its platform's conventions - a native switch, check box or button that
    /// stays pressed, or one StateUI composes where the platform has none - keeping StateUI's state contract.
    public static let layer: ElementLayer = .adaptive

    /// A toggle is a view, tinted, with the words it says beside it - in sight or not, in the font the tree gives
    /// them - and the keys that turn it -
    /// and, on its button, in a menu or on a bar, its picture; its button's box - the room inside it too - and the
    /// picture's place beside its words are a button's.
    public static let tiers: [any Tier.Type] = [
        ViewContract.self, TextualElementContract.self, FontElementContract.self, TintElementContract.self,
        FocusElementContract.self, IconElementContract.self, TextAndIconElementContract.self, ShortcutElementContract.self,
        ToggleElementContract.self, BorderElementContract.self, IconPlacementElementContract.self,
        PaddingElementContract.self, ControlContentElementContract.self,
    ]

    /// Its form: the platform's own, a switch, a box that is ticked or a button that stays pressed while it is on.
    /// Another value makes the toggle anew - each is another control - keeping what it holds.
    public static let kind = ElementProperty<Self, ToggleKind>("kind", layer: .adaptive, remakes: true)

    /// The element's own members.
    public static let members: [any ContractMember] = [kind]
}
