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

    /// Puts it on `controller`'s toolbar items, made again only where they say something else than `standing` says;
    /// `standing` then says what they say.
    func show(on controller: UIViewController, items standing: inout [[UIKitToolbarAction.Said]]?) {
        guard itemsSaid != standing else { return }
        standing = itemsSaid
        Self.turn(controller.toolbarItems ?? [], into: items(on: controller.navigationItem)) {
            controller.setToolbarItems($0, animated: false)
        }
        (controller.navigationController as? UIKitNavigationController)?.showTopsBar()
    }

    /// Turns a bar's `standing` items into `wanted`, which `sets` stands anew. A search the user types in is a view of the
    /// bar's that leaves the window as its items are set, its keyboard with it: beside one the same run of items is turned
    /// in place, and another run gives the search the keyboard again.
    /// Design: docs/design/platforms/uikit/pages.md#the-bars-search
    static func turn(_ standing: [UIBarButtonItem], into wanted: [UIBarButtonItem], sets: ([UIBarButtonItem]) -> Void) {
        let held = { (items: [UIBarButtonItem]) in items.map { $0.customView as? UIKitBarSearchHolder } }
        let (before, after) = (held(standing), held(wanted))
        guard let search = after.lazy.compactMap({ $0 }).first else { return sets(wanted) }
        if before.elementsEqual(after, by: ===), zip(standing, wanted).allSatisfy({ $0.room == $1.room }) {
            for (item, now) in zip(standing, wanted) where !(item.customView is UIKitBarSearchHolder) { item.take(now) }
            return
        }
        let typed = search.isTypedIn
        sets(wanted)
        if typed { search.typeOn() }
    }

    /// The bar's items as UIKit holds them, for a page's foot and for a toolbar standing in content alike: none
    /// where it holds nothing.
    /// The search a phone's bar holds is the one its page's `navigationItem` holds.
    func items(measuring: Bool = false, on navigationItem: UINavigationItem? = nil) -> [UIBarButtonItem] {
        if !systemStandsItsSearch, !measuring, let holder = searchAction?.searchHolder {
            holder.onOpened = showsAgain
            holder.measuring = items(measuring: true)
            // Opened, it stands across the bar alone.
            if holder.isOpened { return [UIBarButtonItem(customView: holder)] }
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
        let between = !measuring && freeRoom.betweenEdges && !taken ? UIBarButtonItem.freeSpace() : UIBarButtonItem.fixedSpace(0)
        between.identifier = Self.betweenIdentifier
        return leading.isEmpty && trailing.isEmpty ? [] : leading + [between] + trailing
    }
}

extension UIBarButtonItem {
    /// The kind of room it is among a bar's items: a space of a width or one as wide as is free, which nothing turns
    /// into the other; nil for an item holding something.
    fileprivate var room: UIBarButtonItem.SystemItem? {
        guard customView == nil, image == nil, (title ?? "").isEmpty, primaryAction == nil, menu == nil else { return nil }
        return tag == Self.freeRoom ? .flexibleSpace : .fixedSpace
    }

    private static let freeRoom = 1

    /// A space as wide as the bar leaves free, told apart from one of a width.
    static func freeSpace() -> UIBarButtonItem {
        let space = UIBarButtonItem.flexibleSpace()
        space.tag = freeRoom
        return space
    }

    /// Shows what `other` shows, standing where it stands.
    fileprivate func take(_ other: UIBarButtonItem) {
        primaryAction = other.primaryAction
        (title, image, landscapeImagePhone) = (other.title, other.image, other.landscapeImagePhone)
        (menu, preferredMenuElementOrder) = (other.menu, other.preferredMenuElementOrder)
        (changesSelectionAsPrimaryAction, isSelected) = (other.changesSelectionAsPrimaryAction, other.isSelected)
        // A view shows in place of all these: words that became a button take theirs away.
        if customView !== other.customView { customView = other.customView }
        (isEnabled, tintColor, width) = (other.isEnabled, other.tintColor, other.width)
        (accessibilityIdentifier, identifier) = (other.accessibilityIdentifier, other.identifier)
        hidesSharedBackground = other.hidesSharedBackground
    }
}
#endif
