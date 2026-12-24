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
        navigation.showsBar = { [weak page] _ in page.map(showsBar) ?? false }
        navigation.onBarResized = { [weak page] in page?.uiKit.paintBarsGradientAgain() }
        if !(navigation.isLent && navigation.holds(controller)) { navigation.setPages([controller], reducingMotion: true) }
        return navigation
    }

    /// Shows the page's bars, or hides them, by what it says now.
    func showBars() {
        navigation?.showTopsBar()
    }
}
#endif
