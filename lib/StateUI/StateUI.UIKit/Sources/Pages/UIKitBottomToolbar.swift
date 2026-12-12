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

    /// What the space between the bar's edges, and its More button, are identified by.
    static let betweenIdentifier = "stateui.toolbar.between"
    static let moreIdentifier = "stateui.toolbar.more"

    /// What the bar's items say, the leading groups, the trailing and the overflow.
    var itemsSaid: [[UIKitToolbarAction.Said]] {
        leadingActions.map { $0.map(\.said) } + [[]] + actions.map { $0.map(\.said) } + [[]] + overflow.map { $0.map(\.said) }
    }

    /// Puts it on `controller`'s toolbar items, made again only where they say something else than `standing` says;
    /// `standing` then says what they say.
    func show(on controller: UIViewController, items standing: inout [[UIKitToolbarAction.Said]]?) {
        guard itemsSaid != standing else { return }
        standing = itemsSaid
        controller.setToolbarItems(items(), animated: false)
        (controller.navigationController as? UIKitNavigationController)?.showTopsBar()
    }

    /// The bar's items as UIKit holds them, for a page's foot and for a toolbar standing in content alike: none
    /// where it holds nothing.
    func items(measuring: Bool = false) -> [UIBarButtonItem] {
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
                items += group.map { measuring ? $0.measuringItem() : $0.barItem(tint: nil) }
            }
            if !more.isEmpty, !items.isEmpty, groups.last?.allSatisfy(\.isRoom) != true { items.append(.fixedSpace()) }
            return items + more
        }
        let leading = separate(leadingActions, [])
        let trailing = separate(actions, overflow.isEmpty ? [] : [more])
        // The free room stands between the edges unless an edge's room takes it; the edges stay told apart either way.
        let between = !measuring && freeRoom.betweenEdges ? UIBarButtonItem.flexibleSpace() : UIBarButtonItem.fixedSpace(0)
        between.identifier = Self.betweenIdentifier
        return leading.isEmpty && trailing.isEmpty ? [] : leading + [between] + trailing
    }
}
#endif
