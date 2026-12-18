// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A page showing several pages, one at a time, with a bar to choose between
/// them.
public enum TabViewContract: ElementContract {
    /// The node type the contract declares.
    public static let nodeType: NodeType = "TabView"

    /// Every base host presents it by its platform's conventions, keeping
    /// StateUI's state contract.
    public static let layer: ElementLayer = .adaptive

    /// Tabs have a bar, are shown as a page with a title and an icon, and
    /// automation finds them by their name.
    public static let tiers: [any Tier.Type] = [
        BarElementContract.self, BarScrollEdgeElementContract.self, PageElementContract.self, AutomationElementContract.self,
        KeyboardElementContract.self,
    ]

    /// Which tab is showing, counted from zero; -1 where the selection names a tab that is not there.
    public static let selectedTab = ElementProperty<Self, Int>(
        "selectedTab", layer: .structure, travels: false, cleared: false)

    /// The user selected another tab, the one it carries.
    public static let selectedTabChanged = ElementEvent<Self, Int>("selectedTabChanged", layer: .adaptive)

    /// The tab the view shows instead of the one the selection named, which is not there: the selection follows it,
    /// and the user chose nothing.
    public static let tabShownInstead = ElementEvent<Self, Int>("tabShownInstead", layer: .structure)

    /// The element's own members.
    public static let members: [any ContractMember] = [selectedTab, selectedTabChanged, tabShownInstead]
}
