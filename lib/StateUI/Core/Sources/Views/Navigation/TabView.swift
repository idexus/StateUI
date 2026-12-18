// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// The tabs: which tabs there are is a collection the author holds, and which
// one shows is a state of the same type, written back when the user selects one.
// Design: docs/design/views/pages.md#tabs-report-an-index

/// Several pages shown one at a time, with a bar to choose between them - a
/// view that stands where a page stands.
///
///     enum Tab: Hashable, CaseIterable { case today, settings }
///
///     struct MainPage: View {
///         @State private var tab: Tab = .today
///
///         var body: some View {
///             TabView(Tab.allCases) { tab in
///                 switch tab {
///                 case .today:    TodayPage()
///                 case .settings: SettingsPage(tab: $tab)
///                 }
///             }
///             .selection($tab)
///         }
///     }
///
///     struct TodayPage: View {
///         var body: some View {
///             Text("Nothing due.")
///                 .pageTitle("Today")                    // the caption
///                 .pageIcon("today.png")             // and the icon
///         }
///     }
///
/// A tab's caption and icon are what its view says of its page, `.pageTitle` and
/// `.pageIcon`. A `NavigationStack` inside a tab takes them the same way and keeps
/// its own path while the user is on another tab.
///
/// Moving between tabs from code is assigning the binding, `tab = .settings`;
/// a tab the user selects is written back into it. Tabs are data: describing
/// another array adds or removes tabs, and when the showing tab is removed the
/// platform shows another and the binding follows it - nothing while there
/// are no tabs. A tab moved stays shown, at its new place.
///
/// Each tab must be a distinct value. A page is keyed by its tab alone, so tabs
/// can be reordered without their pages being rebuilt.
public struct TabView<Tab: Hashable>: ElementView, Arrangement, BarElement, BarScrollEdgeElement, AutomationElement,
    KeyboardElement {
    /// The node this page describes.
    public var node: Node

    /// The tabs offered, in order - what a selection's index is a place in.
    private var tabs: [Tab] = []

    /// Tabs over `tabs`, one page each, the platform choosing which shows
    /// until the user does.
    ///
    /// - Parameters:
    ///   - tabs: what the tab bar offers, in order - the author's own type,
    ///     each value distinct.
    ///   - destination: the page for one tab.
    public init<Tabs: RandomAccessCollection, Destination: View>(
        _ tabs: Tabs,
        @ViewBuilder destination: (Tab) -> Destination
    ) where Tabs.Element == Tab {
        self.tabs = Array(tabs)
        node = Node(
            contract: TabViewContract.self,
            children: tabs.map { tab in
                Self.identified(Node.page(destination(tab)), as: tab)
            })
    }

    /// The tab that is showing, both ways: the tab view reads the state as it is described, and the tab the user
    /// selects lands on it. Without it the platform chooses which shows until the user does.
    ///
    ///     TabView(Tab.allCases) { tab in … }
    ///         .selection($tab)
    public func selection(_ state: Binding<Tab>) -> Modified {
        let ordered = tabs
        return modified { node in
            // The current page as its index among the children, and none where the state names no tab.
            // Design: docs/design/views/pages.md#tabs-report-an-index
            node.readsWhenDescribed(writing: TabViewContract.selectedTab.token) { node in
                node.write(TabViewContract.selectedTab, ordered.firstIndex(of: state.wrappedValue) ?? -1)
            }

            // The tab the host shows where the state named one that went: the state follows it as the platform's,
            // which no observer hears; a state that cannot take it keeps its own.
            node.addHandler(TabViewContract.tabShownInstead.token) {
                guard let index = EventBuffer.current.value()?.int, ordered.indices.contains(index) else { return }
                _ = state.put(ordered[index], origin: .measurement)
            }

            // The user's selection, as that index: the tab the state holds, chosen again, is heard by none; another
            // is written before any handler runs, whichever was written first.
            let changed = TabViewContract.selectedTabChanged.token
            node.addAdmission(changed) { payload in
                guard let index = payload?.first?.int, ordered.indices.contains(index) else { return false }
                return ordered[index] != state.wrappedValue
            }
            node.events[changed, default: []].insert(GatedHandler(step: {
                guard let index = EventBuffer.current.value()?.int, ordered.indices.contains(index),
                      ordered[index] != state.wrappedValue
                else { return }

                // The user's: a converted state's way back takes it as a gesture's, never as a program's write.
                _ = state.put(ordered[index], origin: .user)
            }), at: 0)
        }
    }

    /// Hears the user select another tab, after the selection's write - with `.selection(_:)` or without, written
    /// before it or after: the handler reads the state there. The tab the state holds chosen again, or the state
    /// written by the application, is heard by none.
    ///
    ///     TabView(Tab.allCases) { tab in … }
    ///         .selection($tab)
    ///         .onSelectionChanged { visited.insert(tab) }
    public func onSelectionChanged(_ handler: @escaping @MainActor () throws -> Void) -> Modified {
        modified { $0.addHandler(TabViewContract.selectedTabChanged.token, handler) }
    }

    /// The same, with a handler that awaits: its `policy` says what another selection does while a run is under way.
    public func onSelectionChanged(policy: GatePolicy, _ handler: @escaping EventHandler) -> Modified {
        modified { $0.addHandler(TabViewContract.selectedTabChanged.token, gate: .own(policy), handler) }
    }

    /// The same, through `gate`, which every handler and task written with it shares.
    public func onSelectionChanged(gate: Gate, _ handler: @escaping EventHandler) -> Modified {
        modified { $0.addHandler(TabViewContract.selectedTabChanged.token, gate: .shared(gate), handler) }
    }

    /// A page node wearing the key its tab gives it.
    private static func identified(_ node: Node, as tab: some Hashable) -> Node {
        var copy = node
        copy.identify(tab)
        return copy
    }
}
