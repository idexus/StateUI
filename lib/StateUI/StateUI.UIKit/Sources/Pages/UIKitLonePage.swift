// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// Where a window or a sidebar view's column stands a page that stands in no stack: on a navigation controller, which
/// shows its top bar and its toolbar as a stack's does. The page keeps its controller as either bar comes or goes.
/// Design: docs/design/platforms/uikit/pages.md#the-bar
@MainActor
final class UIKitLonePage {
    private var navigation: UIKitNavigationController?

    /// The controller standing `arrangement`: a page's navigation controller, its top bar shown while `showsBar` says so;
    /// any other arrangement's own.
    func standing(
        _ arrangement: MountedElement?, showsBar: @escaping @MainActor (MountedElement) -> Bool
    ) -> UIViewController? {
        guard let page = arrangement, page.type == PageContract.nodeType, let controller = page.uiKit.controller else {
            navigation = nil
            return arrangement?.uiKit.standingController
        }
        let navigation = navigation ?? UIKitNavigationController()
        self.navigation = navigation
        navigation.showsBar = { [weak page] _ in page.map(showsBar) ?? false }
        navigation.onBarResized = { [weak page] in page?.uiKit.paintBarsGradientAgain() }
        navigation.setPages([controller], reducingMotion: true)
        return navigation
    }

    /// Shows the page's bars, or hides them, by what it says now.
    func showBars() {
        navigation?.showTopsBar()
    }
}
#endif
