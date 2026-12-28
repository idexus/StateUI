// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// What the bar at a page's foot shows (`.toolbar(.bottom)`): its groups at either edge and those in its overflow
/// menu, on the toolbar of the page's navigation controller, which shows while its top page holds items.
/// Design: docs/design/platforms/uikit/pages.md#the-bar-at-the-foot
@MainActor
struct UIKitBottomToolbar {
    var leadingActions: [[UIKitToolbarAction]] = []
    var actions: [[UIKitToolbarAction]] = []
    /// The groups behind the overflow, each a section of its menu.
    var overflow: [[UIKitToolbarAction]] = []
    /// Where the bar's free room goes (`BarFreeRoom`): between the edges unless an edge's room takes it.
    var freeRoom = BarFreeRoom(start: false, end: false)

    /// Whether the system stands the bar's search among its items, as it does a phone's; and what has the bar shown again
    /// as a search of its own opens across it.
    var systemStandsItsSearch = false
    var showsAgain: (() -> Void)?

    /// The bar's search, and the action standing it; nil for none.
    private var searchAction: UIKitToolbarAction? { (leadingActions + actions).joined().first { $0.search != nil } }
    private var search: (view: UIKitBarSearchView, collapses: Bool)? { searchAction?.search }

    /// What the space between the bar's edges, and its More button, are identified by.
    static let betweenIdentifier = "stateui.toolbar.between"
    static let moreIdentifier = "stateui.toolbar.more"

    /// What the bar's items say, the leading groups, the trailing and the overflow.
    var itemsSaid: [[UIKitToolbarAction.Said]] {
        let said = { (action: UIKitToolbarAction) in
            var said = action.said
            said.searchIsOpened = !systemStandsItsSearch && action.searchHolder?.isOpened == true
            return said
        }
        return leadingActions.map { $0.map(said) } + [[]] + actions.map { $0.map(said) } + [[]] + overflow.map { $0.map(said) }
    }

    /// Puts it on `controller`'s toolbar items, made again only where they say something else than `owner` had them say.
    /// A search opening as it is given its room has the bar shown again from inside: what is said is noted first.
    func show(on controller: UIViewController, for owner: UIKitElement) {
        readySearch(on: controller)
        guard itemsSaid != owner.toolbarItemsSaid else { return }
        owner.toolbarItemsSaid = itemsSaid
        controller.setToolbarItems(items(on: controller.navigationItem), animated: false)
        (controller.navigationController as? UIKitNavigationController)?.showTopsBar()
    }

    /// Has the bar's own search take its bar in and fold as it is told to, before the bar's items are chosen by how it
    /// stands: told so by the bar that composes them, it has nothing shown again.
    func readySearch(on owner: UIResponder) {
        guard !systemStandsItsSearch, let action = searchAction, let search = action.search,
              let holder = action.element?.holder(of: search.view, on: owner) else { return }
        holder.onOpened = nil
        holder.collapses = search.collapses
        holder.take()
        holder.onOpened = showsAgain
    }

    /// The bar's items as UIKit holds them, for a page's foot and for a toolbar standing in content alike: none
    /// where it holds nothing.
    /// The search a phone's bar holds is the one its page's `navigationItem` holds.
    func items(measuring: Bool = false, on navigationItem: UINavigationItem? = nil) -> [UIBarButtonItem] {
        if !systemStandsItsSearch, !measuring, let holder = searchAction?.searchHolder {
            holder.measuring = items(measuring: true)
            // Opened, it stands across the bar alone.
            if holder.isOpened { return [holder.item].compactMap { $0 } }
        }
        let more = UIBarButtonItem(
            title: CoreLink().chromeWords.more, image: UIImage(systemName: "ellipsis.circle"), primaryAction: nil,
            menu: measuring ? nil : UIKitToolbarAction.overflowMenu(overflow))
        more.identifier = Self.moreIdentifier
        // Each group its own background - apart by a fixed space - the leading ones before the space between the
        // edges, the rest after it; the space and the More button stand as the same items from page to page.
        let separate = { (groups: [[UIKitToolbarAction]], more: [UIBarButtonItem]) -> [UIBarButtonItem] in
            var items: [UIBarButtonItem] = []
            for (index, group) in groups.enumerated() {
                let room = group.allSatisfy(\.isRoom)
                if index > 0, !room, !groups[index - 1].allSatisfy(\.isRoom) { items.append(.fixedSpace()) }
                items += group.map { action in
                    if measuring { return action.measuringItem() }
                    if action.search != nil, systemStandsItsSearch, let navigationItem {
                        return navigationItem.searchBarPlacementBarButtonItem
                    }
                    return action.barItem(tint: nil)
                }
            }
            if !more.isEmpty, !items.isEmpty, groups.last?.allSatisfy(\.isRoom) != true { items.append(.fixedSpace()) }
            return items + more
        }
        let leading = separate(leadingActions, [])
        let trailing = separate(actions, overflow.isEmpty ? [] : [more])
        // The free room stands between the edges unless an edge's room takes it; the edges stay told apart either way.
        // A search the system stands as a field takes that room itself.
        let taken = systemStandsItsSearch && search?.collapses == false
        let between = !measuring && freeRoom.betweenEdges && !taken ? UIBarButtonItem.flexibleSpace() : UIBarButtonItem.fixedSpace(0)
        between.identifier = Self.betweenIdentifier
        return leading.isEmpty && trailing.isEmpty ? [] : leading + [between] + trailing
    }
}
#endif
