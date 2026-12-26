// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// What a page's bar shows: its title or the view standing in for it, its groups of actions
/// at either edge and those in its overflow menu, whether it shows and offers the way back, and its colors.
/// Design: docs/design/platforms/uikit/pages.md#the-bar
@MainActor
struct UIKitPageChrome {
    var title = ""
    /// Whether the bar shows the title; the title names the way back all the same.
    var showsTitle = true
    /// Where the title stands on the bar: in its middle, UIKit's own, or at its start.
    var titlePosition = TitlePosition.automatic
    var showsBar = true
    var offersBack = true
    /// What the way back from the page above this one says; nil for UIKit's own.
    var backButtonTitle: String?
    var barBackground: MemberValue?
    var barMaterial = HostMaterial(nil)
    var barForeground: MemberValue?
    var leadingActions: [[UIKitToolbarAction]] = []
    var actions: [[UIKitToolbarAction]] = []
    /// The groups behind the overflow, each a section of its menu.
    var overflow: [[UIKitToolbarAction]] = []
    /// What the bar's way back says and does where a stack around the page's own pops; nil where UIKit's own does.
    var popsAround: (words: String, pop: () -> Void)?
    /// What the bar's close button does, where the page's stack stands in a sheet and offers one; nil for none.
    var closes: (() -> Void)?
    /// The page's search, the search controller the navigation item holds; nil for none. Whether it is the bar's at the
    /// page's foot, which the system stands among its items, and whether it always collapses into its magnifier.
    var search: UISearchController?
    var searchStandsAtTheFoot = false
    var searchCollapses = false

    /// What the bar's buttons say, the leading groups, the trailing, the overflow and the close.
    var buttonsSaid: [[UIKitToolbarAction.Said]] {
        leadingActions.map { $0.map(\.said) } + [[]] + actions.map { $0.map(\.said) } + [[]]
            + overflow.map { $0.map(\.said) } + [closes == nil ? [] : [Self.closeSaid]]
    }

    /// What the close button says among the bar's buttons, and the identifier of its action.
    private static let closeSaid = UIKitToolbarAction.Said(
        title: "", icon: nil, isEnabled: true, isDestructive: false, identifier: closeIdentifier.rawValue, mount: nil,
        isOn: nil)
    static let closeIdentifier = UIAction.Identifier("stateui.close")

    /// Puts it on `item`, the page's on `bar`, which a navigation controller shows, its background `barSize` - its
    /// buttons made again only where they say something else than `standing` says, else recolored; `standing` then
    /// says what they say.
    func show(on item: UINavigationItem, in bar: UINavigationBar?, barSize: CGSize, buttons standing: inout [[UIKitToolbarAction.Said]]?) {
        item.title = title
        // A title at the bar's start is UIKit's browser layout: after the way back, the actions at the other edge.
        // Design: docs/design/platforms/uikit/pages.md#the-bar
        let style: UINavigationItem.ItemStyle = titlePosition == .start ? .browser : .navigator
        if item.style != style { item.style = style }
        // A page showing no title stands nothing in its place: the item keeps the title for the way back.
        if !showsTitle {
            if !(item.titleView is UIKitNoTitleView) { item.titleView = UIKitNoTitleView() }
        } else if item.titleView is UIKitNoTitleView {
            item.titleView = nil
        }
        // Folded it holds no words, which would narrow the page unseen; one being edited stays as it stands.
        // Design: docs/design/platforms/uikit/pages.md#the-bars-search
        let edited = item.searchController === search && search?.isActive == true
        let folds = searchCollapses && (edited ? item.preferredSearchBarPlacement == .integratedButton
            : search?.searchBar.text?.isEmpty != false)
        let placement: UINavigationItem.SearchBarPlacement = folds ? .integratedButton
            : searchStandsAtTheFoot ? .integrated : .automatic
        // One search in place of another on a page in sight comes after a pass with none, and so does the same one placed
        // another way: UIKit stands a search moved off its toolbar in one go on neither bar, and leaves one in sight as
        // it stood. Design: docs/design/platforms/uikit/pages.md#the-bars-search
        let moves = item.searchController !== search || item.preferredSearchBarPlacement != placement
        if moves, item.searchController != nil {
            item.searchController = nil
            bar?.superview?.layoutIfNeeded()
        }
        // Each bar's search stands on that bar: the system moves a phone's to the foot unless it is told not to.
        // Design: docs/design/platforms/uikit/pages.md#the-bars-search
        if item.searchBarPlacementAllowsToolbarIntegration != searchStandsAtTheFoot {
            item.searchBarPlacementAllowsToolbarIntegration = searchStandsAtTheFoot
        }
        if item.preferredSearchBarPlacement != placement { item.preferredSearchBarPlacement = placement }
        // Under the title it stays in sight: a search hidden until the page is pulled down is one nobody sees.
        item.hidesSearchBarWhenScrolling = false
        if item.searchController !== search {
            item.searchController = search
            (search?.searchBar as? UIKitBarSearchView)?.item = item
        }
        item.hidesBackButton = !offersBack
        if item.backButtonTitle != backButtonTitle { item.backButtonTitle = backButtonTitle }
        // UIKit makes its back button of the action on a stack's first page too, its arrow drawn by the bar - on a bar in
        // sight only as the item shows its button again.
        // Design: docs/design/platforms/uikit/pages.md#the-bar
        if item.backAction?.title != popsAround?.words {
            item.hidesBackButton = true
            item.backAction = popsAround.map { around in UIAction(title: around.words) { _ in around.pop() } }
            item.hidesBackButton = !offersBack
        }
        // Each group its own background; the leading ones beside the way back.
        // Design: docs/design/platforms/uikit/pages.md#the-bar
        item.leftItemsSupplementBackButton = true
        // Words on a painted bar: the color written, else light on a dark bar and dark on a light one.
        let painted = barBackground != nil || barForeground != nil
        let words = painted ? BandTextColor.color(on: barBackground, written: barForeground) : nil
        let foreground = words.flatMap(UIColor.init(stateUI:))
        if buttonsSaid != standing {
            standing = buttonsSaid
            item.leadingItemGroups = leadingActions.map { Self.group($0.map { $0.barItem(tint: foreground) }) }
            // Named More: a picture on the bar, its title in UIKit's own menu of what a narrow bar has no room for.
            let menu = overflow.isEmpty ? [] : [[UIBarButtonItem(
                title: CoreLink().chromeWords.more, image: UIImage(systemName: "ellipsis.circle"), primaryAction: nil,
                menu: UIKitToolbarAction.overflowMenu(overflow))]]
            menu.joined().forEach { $0.tintColor = foreground }
            // The sheet's close at the trailing edge, UIKit's own button.
            let close = closes.map { closes in
                [UIBarButtonItem(systemItem: .close, primaryAction: UIAction(identifier: Self.closeIdentifier) { _ in
                    closes()
                })]
            }
            close?.forEach { $0.tintColor = foreground }
            item.trailingItemGroups = actions.map { Self.group($0.map { $0.barItem(tint: foreground) }) }
                + menu.map(Self.group) + (close.map { [Self.group($0)] } ?? [])
        } else {
            for (group, actions) in zip(item.leadingItemGroups + item.trailingItemGroups, leadingActions + actions) {
                for (button, action) in zip(group.barButtonItems, actions) {
                    button.tintColor = action.tint(foreground)
                    (button.customView as? UIKitBarLabel)?.tint(foreground)
                }
            }
            item.trailingItemGroups.dropFirst(actions.count).flatMap(\.barButtonItems).forEach {
                $0.tintColor = foreground
            }
        }

        guard painted else {
            (item.standardAppearance, item.scrollEdgeAppearance) = (nil, nil)
            return
        }
        let appearance = UINavigationBarAppearance()
        appearance.stand(on: barMaterial, size: barSize)
        if let foreground {
            appearance.titleTextAttributes = [.foregroundColor: foreground]
            appearance.largeTitleTextAttributes = [.foregroundColor: foreground]
            appearance.buttonAppearance.normal.titleTextAttributes = [.foregroundColor: foreground]
            appearance.backButtonAppearance.normal.titleTextAttributes = [.foregroundColor: foreground]
            let back = UIImage(systemName: "chevron.backward")?.withTintColor(foreground, renderingMode: .alwaysOriginal)
            appearance.setBackIndicatorImage(back, transitionMaskImage: back)
        }
        (item.standardAppearance, item.scrollEdgeAppearance) = (appearance, appearance)
    }

    /// One group of the bar's items, drawn on one background.
    private static func group(_ items: [UIBarButtonItem]) -> UIBarButtonItemGroup {
        UIBarButtonItemGroup(barButtonItems: items, representativeItem: nil)
    }
}
/// What a bar shows in place of the title of a page showing none.
private final class UIKitNoTitleView: UIView {}
#endif
