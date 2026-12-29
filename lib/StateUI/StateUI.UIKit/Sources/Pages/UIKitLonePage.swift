// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// Where a window, a sheet, a tab or a sidebar view's column stands a page that stands in no stack, and a column its tabs: on a
/// navigation controller, which shows their top bar and their toolbar as a stack's does. What it stands keeps its controller
/// as either bar comes or goes.
/// Design: docs/design/platforms/uikit/pages.md#the-bar
@MainActor
final class UIKitLonePage {
    private var navigation: UIKitNavigationController?

    /// What a sheet's round corners take of the page's room at its top, as far as UIKit said yet, and what runs as it says
    /// more.
    private var cornersTake: CGFloat = 0
    var onCornersTakeMore: (() -> Void)?

    /// The controller standing `arrangement`: for one of `types`, a page always among them, a navigation controller, its
    /// top bar shown while `showsBar` says so; any other arrangement's own.
    func standing(
        _ arrangement: MountedElement?, types: Set<NodeType> = [],
        showsBar: @escaping @MainActor (MountedElement) -> Bool
    ) -> UIViewController? {
        guard let page = arrangement, page.type == .page || types.contains(page.type),
              let controller = page.uiKit.standingController
        else {
            navigation = nil
            return arrangement?.uiKit.standingController
        }
        let navigation = navigation ?? UIKitNavigationController()
        self.navigation = navigation
        navigation.showsBar = { [weak page] _ in
            guard let page else { return false }
            return showsBar(page) || (page.standsAlone && !page.uiKit.menusInOverflow.isEmpty)
        }
        navigation.onPageLaidOut = { [weak self] in self?.readCorners() }
        navigation.onBarResized = { [weak page] in page?.uiKit.paintBarsGradientAgain() }
        if !(navigation.isLent && navigation.holds(controller)) { navigation.setPages([controller], reducingMotion: true) }
        return navigation
    }

    /// How much taller than its page a sheet with a bar at the page's foot stands: the bar, and what the sheet's round corners
    /// take of the page's room at its top; nothing where it shows none.
    /// Design: docs/design/platforms/uikit/pages.md#sheets
    var footHeight: Double {
        guard let navigation, !navigation.isToolbarHidden else { return 0 }
        return Double(navigation.toolbar.sizeThatFits(navigation.view.bounds.size).height + cornersTake)
    }

    /// Reads the corners once the sheet stands. The room they take only grows: a size asked for it lays the page out again,
    /// for a moment as if they took none.
    private func readCorners() {
        guard onCornersTakeMore != nil, let navigation, !navigation.isToolbarHidden,
              let page = navigation.topViewController?.viewIfLoaded, page.window != nil
        else { return }
        // The corners' alone, past the safe area: what covers the sheet a while is none of its size.
        let taken = page.insetsOfARoom.top - page.safeAreaInsets.top
        guard taken > cornersTake else { return }
        cornersTake = taken
        onCornersTakeMore?()
    }

    /// Shows the page's bars, or hides them, by what it says now.
    func showBars() {
        navigation?.showTopsBar()
    }
}
#endif
