// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The platform's own collection of items: StateUI says which items there
/// are, in order, and builds the one the platform asks for; the platform
/// scrolls them, holds each in a cell it reuses, lets the user select and
/// open one, and tells assistive technology about them.
public enum ItemsViewContract: ElementContract {
    /// The node type the contract declares.
    public static let nodeType: NodeType = "ItemsView"

    /// Every base host presents it with its native control.
    public static let layer: ElementLayer = .native

    /// A collection is a view, pulled to refresh its items.
    public static let tiers: [any Tier.Type] = [
        ViewContract.self, FocusElementContract.self, RefreshElementContract.self, SafeAreaElementContract.self,
    ]

    /// Every item, header and footer it shows, by identity, in order.
    public static let items = ElementProperty<Self, ItemsEntries>("items", layer: .native, travels: false)

    /// Down, across, or in columns.
    public static let itemsLayout = ElementProperty<Self, ItemsLayout>("itemsLayout", layer: .native, travels: false)

    /// How many items the user can select.
    public static let selectionMode = ElementProperty<Self, SelectionMode>(
        "selectionMode", layer: .native, travels: false)

    /// The selected items' identities, in the order they show.
    public static let selectedItems = ElementProperty<Self, [String]>(
        "selectedItems", layer: .native, travels: false)

    /// The user selected items or let them go: every selected identity, in the
    /// order they show.
    public static let selectedItemsChanged = ElementEvent<Self, [String]>("selectedItemsChanged", layer: .native)

    /// The user opened an item - a tap or a click, once a quick run, where it changes no selection of many;
    /// Return on the selected item of a list selecting one - naming its identity.
    public static let itemActivated = ElementEvent<Self, String>("itemActivated", layer: .adaptive)

    /// How many items may still follow the last one in view when `endReached`
    /// is raised.
    public static let endReachedWithin = ElementProperty<Self, Int>(
        "endReachedWithin", layer: .native, travels: false)

    /// The user scrolled within `endReachedWithin` items of the end.
    public static let endReached = ElementEvent<Self, Void>("endReached", layer: .native)

    /// The identities the host now holds in its cells, whose subtrees it
    /// needs built.
    public static let itemsReachChanged = ElementEvent<Self, [String]>("itemsReachChanged", layer: .structure)

    /// Scrolls until the item of an identity stands where the alignment says, as
    /// the platform scrolls; answered once it stands there, its row built.
    public static let scrollTo = ElementAct<Self, (String, ScrollAlignment), Void>("scrollTo", layer: .native)

    /// The element's own members.
    public static let members: [any ContractMember] = [
        items, itemsLayout, selectionMode, selectedItems, selectedItemsChanged, itemActivated, endReachedWithin,
        endReached, itemsReachChanged, scrollTo,
    ]
}
