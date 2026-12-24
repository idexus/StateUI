// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A TabView: UIKit's own tab bar controller over its tabs, each named by its page's title and picture. Which tab
/// shows is the host layer's rule (`TabSelection`); the user's selection is told as the tab before and the tab now.
/// Design: docs/design/platforms/uikit/pages.md#tabs
@MainActor
final class UIKitTabBarController: UITabBarController, UITabBarControllerDelegate, UINavigationControllerDelegate,
    UIKitSheetStanding {
    /// What runs once the controller has left the screen, as a sheet (`UIKitSheetStanding`).
    var leftScreen: (() -> Void)?

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        leftScreen?()
    }

    /// Where the tabs' pages that stand alone stand, by the page's identity.
    var lonePages: [ElementID: UIKitLonePage] = [:]

    /// Which tab the controller shows.
    private(set) var selection = TabSelection()

    /// What the controller does when the user selects a tab, handed the one it showed and the one it shows.
    var onSelection: ((_ previous: Int, _ selected: Int) -> Void)?

    init() {
        super.init(nibName: nil, bundle: nil)
        delegate = self
        hearMoreList()
    }

    /// Hears the More list, which UIKit makes anew as the tabs outgrow the bar again - more tabs, or a narrower window.
    private func hearMoreList() {
        if moreNavigationController.delegate !== self { moreNavigationController.delegate = self }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("UIKitTabBarController is made in code")
    }

    /// What runs as the tab bar takes another width - laid out the first time, the device turned, the window resized.
    var onBarResized: (() -> Void)?
    private var barWidth: CGFloat = 0

    /// What runs as the More list shows a tab, or shows it no more - the window made narrow or wide too, with no tab
    /// selected: the bars around it have another way back.
    var onListed: (() -> Void)?
    private var showedAListedTab = false

    /// Whether the tab in sight stands on the More list: UIKit says the list is selected, or the tab it shows.
    var showsAListedTab: Bool {
        let more = moreNavigationController
        return selectedViewController === more ? more.viewControllers.count > 1 : selectedViewController?.parent === more
    }

    private func followTheList() {
        guard showsAListedTab != showedAListedTab else { return }
        showedAListedTab.toggle()
        onListed?()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        hearMoreList()
        followTheList()
        guard tabBar.bounds.width != barWidth else { return }
        barWidth = tabBar.bounds.width
        onBarResized?()
    }

    /// The tabs, each its controller and what its bar shows of it, and the tab the tree asks for, where the user has
    /// not selected another since; answers the tab shown instead of one the tree named that went, to tell it.
    @discardableResult
    func show(_ tabs: [(id: ElementID, controller: UIViewController, tab: ShownChoice)], requested: Int?) -> Int? {
        let controllers = tabs.map(\.controller)
        let stood = viewControllers ?? []
        if !stood.elementsEqual(controllers, by: ===) {
            let more = moreNavigationController
            // UIKit drops its More list with the tab it shows: one taken away goes back first.
            if let page = more.topViewController, let open = stood.first(where: { Self.stands(page, in: $0) }),
               !controllers.contains(where: { $0 === open }) {
                more.popToRootViewController(animated: false)
            }
            setViewControllers(controllers, animated: false)
            // The order of the tabs is the application's: the More list offers nobody to edit it.
            customizableViewControllers = nil
            hearMoreList()
        }
        for tab in tabs { tab.controller.tabBarItem.show(tab.tab) }
        let asked = selection.ask(requested, among: tabs.map(\.id))
        if let shown = selection.shown(among: controllers.count), selectedIndex != shown { selectedIndex = shown }
        // UIKit leaves this controller the parent of a tab taken off its More list, past its own end.
        for gone in stood where gone.parent === self && !controllers.contains(where: { $0 === gone }) {
            gone.willMove(toParent: nil)
            gone.removeFromParent()
        }
        return asked.tell
    }

    /// The tab bar's material and colors: its own where the tree says none.
    func showColors(material: HostMaterial, foreground: MemberValue?) {
        let background = material.painted
        guard background != nil || foreground != nil else {
            (tabBar.standardAppearance, tabBar.scrollEdgeAppearance) = (UITabBarAppearance(), nil)
            return
        }
        let appearance = UITabBarAppearance()
        appearance.stand(on: material, size: tabBar.bounds.size)
        // Words on a painted bar: the color written, else light on a dark bar and dark on a light one.
        // In every layout: stacked, and inline on an iPad and a phone turned.
        if let color = BandTextColor.color(on: background, written: foreground).flatMap(UIColor.init(stateUI:)) {
            for layout in [
                appearance.stackedLayoutAppearance, appearance.inlineLayoutAppearance,
                appearance.compactInlineLayoutAppearance,
            ] {
                layout.selected.iconColor = color
                layout.selected.titleTextAttributes = [.foregroundColor: color]
            }
        }
        (tabBar.standardAppearance, tabBar.scrollEdgeAppearance) = (appearance, appearance)
    }

    /// Shows the bars of the tabs' pages that stand alone, or hides them, by what each says now.
    func showBars() {
        lonePages.values.forEach { $0.showBars() }
        showMoresToolbar(of: moreNavigationController.topViewController, animated: false)
    }

    /// The More list stands a page on its own stack, whose toolbar shows while the page holds items for it.
    private func showMoresToolbar(of page: UIViewController?, animated: Bool) {
        let bare = page?.toolbarItems?.isEmpty ?? true
        if bare != moreNavigationController.isToolbarHidden { moreNavigationController.setToolbarHidden(bare, animated: animated) }
    }

    func navigationController(_ navigation: UINavigationController, willShow shown: UIViewController, animated: Bool) {
        guard navigation === moreNavigationController else { return }
        showMoresToolbar(of: shown, animated: animated)
    }

    /// A tab the user selected from the More list - a phone offers six and more so - which the list shows on its own
    /// stack, never through the tab bar's selection.
    func navigationController(_ navigation: UINavigationController, didShow shown: UIViewController, animated: Bool) {
        guard navigation === moreNavigationController else { return }
        showMoresToolbar(of: shown, animated: false)
        tabBarController(self, didSelect: shown)
        followTheList()
    }

    func tabBarController(_ controller: UITabBarController, didSelect selected: UIViewController) {
        defer { followTheList() }
        // The More list takes a page off the navigation controller it stands alone on.
        // More again, a page still open on its list: that page's tab is the one in sight.
        let more = moreNavigationController
        let shown = selected === more ? more.viewControllers.dropFirst().first ?? selected : selected
        guard let tabs = viewControllers, let index = tabs.firstIndex(where: { Self.stands(shown, in: $0) }),
              let previous = selection.select(index, of: tabs.count)
        else { return }
        onSelection?(previous, index)
    }

    /// Whether `shown` is `tab`, or the page the More list took off it.
    private static func stands(_ shown: UIViewController, in tab: UIViewController) -> Bool {
        tab === shown || (tab as? UIKitNavigationController)?.holds(shown) == true
    }
}
#endif
