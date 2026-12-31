// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIUIKit
@_spi(Host) import StateUIConformance

/// What the UIKit driver reads of windows and pages, and does to them: each from UIKit's own controllers - a window's
/// scene, a page's bar and tab item, a tab bar's selection, a sidebar view's sidebar - and through their own paths.
/// Design: docs/design/platforms/uikit/conformance.md#what-the-driver-reads
extension UIKitDriver {
    /// A window's title, as its scene holds it, and its background.
    func windowHolds(_ property: PropertyKey, _ element: MountedElement) throws -> MemberValue? {
        guard let window = runtime?.roster.windows.first(where: { $0.0 === element })?.1.window else {
            throw DriverCannot(reading: property, of: element)
        }
        switch property {
        case WindowContract.title.token: return (window.windowScene?.title ?? "").memberValue
        case .background: return window.backgroundColor.map { StandIns.material(painted: Self.color($0)).memberValue }
        default: throw DriverCannot(reading: property, of: element)
        }
    }

    /// What a page or an arrangement of pages holds: its tab's title and picture where it stands on a tab, its bar,
    /// a tabbed view's tab and a sidebar view's sidebar; nil for any other element.
    func pageHolds(_ property: PropertyKey, _ element: MountedElement) throws -> MemberValue? {
        // A menu's heading: the title of the section it heads, as UIKit was handed it.
        if element.type == .menuHeading {
            builtMenusForTesting(around: element)
            guard property == .text, let section = (element.native as? UIKitElement)?.menuSection else {
                throw DriverCannot(reading: property, of: element)
            }
            return section.title.memberValue
        }
        // A picker's group in a menu: its rows' words, the one standing on, whether they can be chosen.
        if element.type == .menuPicker {
            let rows = menuRows(of: element)
            switch property {
            case .options: return .strings(rows.map(\.title))
            case .icons: return Self.pictures(rows.map(\.image))
            case .selectedIndex: return (rows.firstIndex { $0.state == .on } ?? -1).memberValue
            case .isEnabled: return rows.allSatisfy { !$0.attributes.contains(.disabled) }.memberValue
            default: throw DriverCannot(reading: property, of: element)
            }
        }
        if [.menuItem, .menuToggle].contains(element.type), let command = menuCommand(of: element) {
            switch property {
            case .text: return command.title.memberValue
            case .icon: return command.image?.accessibilityIdentifier.map { .string($0) }
            case .isEnabled: return (!command.attributes.contains(.disabled)).memberValue
            case ActionElementContract.role.token: return (command.attributes.contains(.destructive) ? ActionRole.destructive : .normal).memberValue
            case .isOn: return (command.state == .on).memberValue
            case .accessibilityIdentifier: return command.accessibilityIdentifier.map { .string($0) }
            case .keyboardShortcut: return UIKitShortcuts.shortcut(of: command)?.memberValue
            default: break
            }
        }
        // A menu one level down: its words and its picture, as UIKit was handed them.
        if element.type == .menu, let submenu = menuSubmenu(of: element) {
            switch property {
            case .text: return submenu.title.memberValue
            case .icon: return submenu.image?.accessibilityIdentifier.map { .string($0) }
            default: break
            }
        }
        // Words on a bar: its label, its picture before it.
        if element.type == .toolbarLabel, let label = (element.native as? UIKitElement)?.barLabel {
            switch property {
            case .text: return label.words.text?.memberValue
            case .icon: return label.picture.image?.accessibilityIdentifier.map { .string($0) }
            case .accessibilityIdentifier: return label.accessibilityIdentifier.map { .string($0) }
            default: break
            }
        }
        if [.menuItem, .menuToggle, .toolbarButton, .toolbarToggle, .toolbarLabel].contains(element.type),
           let action = menuAction(of: element) {
            switch property {
            case .keyboardShortcut where [.toolbarButton, .toolbarToggle].contains(element.type):
                return element.value(.keyboardShortcut)
            // A setting on the bar stands selected; one behind the overflow, checked.
            case .isOn where element.type == .toolbarToggle:
                return (barButton(answering: action)?.isSelected ?? (action.state == .on)).memberValue
            case .text: return action.title.memberValue
            case .icon: return action.image?.accessibilityIdentifier.map { .string($0) } ?? .nothing
            case .isEnabled: return (!action.attributes.contains(.disabled)).memberValue
            case ActionElementContract.role.token: return (action.attributes.contains(.destructive) ? ActionRole.destructive : .normal).memberValue
            case .isOn: return (action.state == .on).memberValue
            case .accessibilityIdentifier: return action.accessibilityIdentifier.map { .string($0) }
            case .shows where [.toolbarButton, .toolbarToggle].contains(element.type):
                // Words beside its picture: a UIKit bar button shows one or the other.
                if element.value(.shows).flatMap(TextAndIconShown.init(memberValue:)) == .textAndIcon {
                    throw DriverCannot(
                        "show an item's words beside its picture",
                        because: "a UIKit bar button shows its picture or its words, never both")
                }
                guard let button = barButton(answering: action) else { break }
                return TextAndIconReading.said(
                    text: button.image == nil && !(button.title ?? "").isEmpty, icon: button.image != nil)
            default: break
            }
        }
        // A bar's button opening a menu - a picker's - says its words and its picture as its item: it holds no action of its own.
        if element.type == .toolbarButton, [.text, .icon].contains(property), menuAction(of: element) == nil,
           let menu = (element.native as? UIKitElement)?.menuIdentifier, let item = barButton(holding: menu) {
            if property == .icon { return item.image?.accessibilityIdentifier.map { .string($0) } ?? .nothing }
            return (item.title ?? "").memberValue
        }
        if [.barBackground, .barForegroundColor].contains(property) {
            return Self.barHolds(property, of: element)
        }
        guard NodeType.pageTypes.contains(element.type), let controller = (element.native as? UIKitElement)?.controller
        else { return nil }
        // The tab bar shows the item of the controller it holds: the page's, or an arrangement's frame around it.
        let tab = sequence(first: controller, next: \.parent).first { $0.parent is UITabBarController }?.tabBarItem
        let onTab = controller.tabBarController != nil
        switch property {
        case PageElementContract.title.token where onTab: return (tab?.title ?? "").memberValue
        case .icon where onTab: return tab?.image?.accessibilityIdentifier.map { .string($0) }
        case PageElementContract.title.token: return (controller.navigationItem.title ?? "").memberValue
        case .showsBackButton: return (!controller.navigationItem.hidesBackButton).memberValue
        case .showsCloseButton: return (Self.closeAction(on: controller) != nil).memberValue
        // The bar shows the title where it holds no view in its place.
        case .showsTitle: return (controller.navigationItem.titleView == nil).memberValue
        case .titlePosition: return Self.titlePosition(on: controller)?.memberValue
        case .backButtonTitle: return controller.navigationItem.backButtonTitle?.memberValue
        case .showsNavigationBar:
            guard let navigation = controller.navigationController else { return nil }
            return (!navigation.isNavigationBarHidden).memberValue
        case .selectedTab:
            guard let tabs = controller as? UIKitTabBarController else { return nil }
            return tabs.selectedIndex.memberValue
        case .showsSidebar:
            guard let split = controller as? UISplitViewController else { return nil }
            return (split.displayMode != .secondaryOnly).memberValue
        case .showsSidebarToggle:
            guard let split = controller as? UISplitViewController else { return nil }
            return (split.displayModeButtonVisibility != .never).memberValue
        case .sidebarOverlays:
            guard let split = controller as? UISplitViewController else { return nil }
            return (split.splitBehavior == .overlay).memberValue
        case .sidebarBackground, .sidebarOverlayBackground:
            // The sidebar page's view in the place it stands; the other place's material as the sidebar view says it.
            guard let split = controller as? UIKitSidebarViewController else { return nil }
            guard split.overlays == (property == .sidebarOverlayBackground) else {
                return element.sidebarMaterial(over: !split.overlays).paint
            }
            let sidebar = (element.children.first?.native as? UIKitElement)?.controller
            return sidebar?.view.backgroundColor.map { Material.color(Self.color($0)).memberValue }
        default:
            return nil
        }
    }

    /// What the bar an arrangement declares stands on: a tabbed view's tab bar, else the bar of the page it shows -
    /// its material, the color of its title, and the line under a page's title.
    private static func barHolds(_ property: PropertyKey, of element: MountedElement) -> MemberValue? {
        // A toolbar standing in content wears its look itself.
        if element.type == .toolbar, let bar = (element.native as? UIKitElement)?.view as? UIKitToolbarView {
            bar.layoutIfNeeded()
            switch property {
            case .barBackground: return material(of: bar.standardAppearance, asked: bar.material.painted)
            case .barForegroundColor: return bar.foreground.map { color($0).memberValue }
            default: return nil
            }
        }
        if let tabs = (element.native as? UIKitElement)?.controller as? UITabBarController {
            let appearance = tabs.tabBar.standardAppearance
            switch property {
            case .barBackground: return material(of: appearance, asked: element.barMaterial.painted)
            case .barForegroundColor:
                let words = appearance.stackedLayoutAppearance.selected.titleTextAttributes[.foregroundColor]
                return (words as? UIColor).map { color($0).memberValue }
            default: break
            }
        }
        guard let item = (element.visiblePage?.native as? UIKitElement)?.controller?.navigationItem else { return nil }
        switch property {
        case .barBackground:
            return item.standardAppearance.flatMap { material(of: $0, asked: element.barMaterial.painted) }
        case .barForegroundColor:
            return (item.standardAppearance?.titleTextAttributes[.foregroundColor] as? UIColor).map { color($0).memberValue }
        default: return nil
        }
    }

    /// What a bar's appearance stands on: the gradient its picture shows, UIKit's blur in one of its five thicknesses
    /// under its tint, else its color.
    private static func material(of appearance: UIBarAppearance, asked: MemberValue?) -> MemberValue? {
        if let image = appearance.backgroundImage { return gradient(in: image, asked: asked) }
        let tint = appearance.backgroundColor.map(color)
        guard let effect = appearance.backgroundEffect, let thickness = Blur.Thickness.allCases.first(where: {
            UIBlurEffect(style: UIKitBackdropView.style($0)).isEqual(effect)
        }) else { return tint?.memberValue }
        let blur = Blur(thickness)
        return Material.blur(tint.map(blur.tint) ?? blur).memberValue
    }

    /// The gradient a bar's picture shows: `asked`, the line's gradient the tree asks of the bar, where the picture's
    /// pixels show each of its stops' colors where the stop stands - the pixels decide, the tree's gradient says
    /// where to look; nil where they show another.
    private static func gradient(in image: UIImage, asked: MemberValue?) -> MemberValue? {
        guard case .linear(let from, let to, let stops) = HostBrush(asked), let picture = image.cgImage,
              let sRGB = CGColorSpace(name: CGColorSpace.sRGB)
        else { return nil }
        let (width, height) = (picture.width, picture.height)
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = pixels.withUnsafeMutableBytes { bytes -> Bool in
            guard let context = CGContext(
                data: bytes.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: sRGB, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return false }
            context.draw(picture, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }
        for stop in stops {
            guard let wanted = stop.color.color else { return nil }
            // The rows stand top first in memory.
            let x = Int(((from.x + stop.offset * (to.x - from.x)) * Double(width - 1)).rounded())
            let y = Int(((from.y + stop.offset * (to.y - from.y)) * Double(height - 1)).rounded())
            let at = (y * width + x) * 4
            let shown = [pixels[at], pixels[at + 1], pixels[at + 2]]
            guard zip(shown, [wanted.red, wanted.green, wanted.blue]).allSatisfy({ abs(Int($0) - Int($1)) <= 3 })
            else { return nil }
        }
        return asked
    }

    /// The user's acts on pages: the way back a stack's bar offers, a tab selected on the tab bar, an action taken on
    /// a page's bar.
    func performOnPages(_ act: DriverAction, on element: MountedElement) throws {
        let native = element.native as? UIKitElement
        switch act {
        case .goBack where element.type == .window:
            try goBack(in: element)
        case .goBack:
            guard let navigation = native?.controller as? UIKitNavigationController, navigation.viewControllers.count > 1
            else { throw DriverCannot(act, on: element) }
            navigation.popViewController(animated: false)
        case .choose(let place):
            guard let tabs = native?.controller as? UIKitTabBarController, let shown = tabs.viewControllers,
                  shown.indices.contains(place)
            else { throw DriverCannot(act, on: element) }
            // As the tab bar does: the controller is asked, then shows the tab and says so.
            guard tabs.delegate?.tabBarController?(tabs, shouldSelect: shown[place]) ?? true else { return }
            tabs.selectedIndex = place
            tabs.delegate?.tabBarController?(tabs, didSelect: shown[place])
        case .toggle:
            // As the sidebar button UIKit puts on the detail's bar does - an item of UIKit's own, which the sidebar view
            // hands out bare: the column shown where it is hidden, and hidden where it shows.
            guard let split = native?.controller as? UISplitViewController else { throw DriverCannot(act, on: element) }
            split.displayMode == .secondaryOnly ? split.show(.primary) : split.hide(.primary)
        case .activate:
            // The action UIKit holds for this item, found by its element's identifier - never by its words.
            guard let identifier = (element.native as? UIKitElement)?.actionIdentifier,
                  let (action, enabled) = barActions().first(where: { $0.action.identifier == identifier }) else {
                throw DriverCannot(act, on: element)
            }
            // A button or an entry that cannot be taken sends nothing.
            if enabled { UIButton().sendAction(action) }
        default:
            throw DriverCannot(act, on: element)
        }
    }

    /// The window's way back, as the user takes it: the top sheet swiped down, else the stack's back button.
    private func goBack(in window: MountedElement) throws {
        guard let controller = runtime?.roster.windows.first(where: { $0.0 === window })?.1 else {
            throw DriverCannot("go back in a window the host does not show")
        }
        guard let way = controller.shownWindow.backNavigation else {
            throw DriverCannot("go back in a window offering no way back")
        }
        switch way {
        case .dismissSheets:
            // A user swipes a sheet down once UIKit shows it.
            let asked = controller.shownWindow.sheets.count
            if let root = controller.window?.rootViewController {
                for _ in 0..<150 {
                    guard Self.presented(over: root) < asked || root.transitionCoordinator != nil else { break }
                    RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.01))
                }
            }
            guard let root = controller.window?.rootViewController, let top = Self.topSheet(over: root),
                  let presentation = top.presentationController
            else { throw DriverCannot("go back from a sheet UIKit does not present") }
            top.presentingViewController?.dismiss(animated: false)
            presentation.delegate?.presentationControllerDidDismiss?(presentation)
        case .pop(let stack):
            try performOnPages(.goBack, on: stack)
        }
    }

    /// How many controllers stand presented over `root`, each over the one before.
    private static func presented(over root: UIViewController) -> Int {
        var count = 0
        var top = root.presentedViewController
        while let each = top {
            count += 1
            top = each.presentedViewController
        }
        return count
    }

    /// Where the navigation bar over `controller` stands its title, as drawn: at its start where its words' middle
    /// lies well before the bar's, else in its middle - UIKit's own.
    static func titlePosition(on controller: UIViewController) -> TitlePosition? {
        guard let bar = controller.navigationController?.navigationBar, let title = controller.navigationItem.title,
              let words = labels(in: bar).first(where: { $0.text == title && !$0.isHidden && $0.alpha > 0 })
        else { return nil }
        return words.convert(words.bounds, to: bar).midX < bar.bounds.midX - 24 ? .start : .automatic
    }

    /// Every label under `view`.
    private static func labels(in view: UIView) -> [UILabel] {
        view.subviews.flatMap { subview -> [UILabel] in
            if let label = subview as? UILabel { return [label] }
            return labels(in: subview)
        }
    }

    /// The close button's action on the bar over `controller`'s page; nil where it offers none.
    static func closeAction(on controller: UIViewController) -> UIAction? {
        controller.navigationItem.trailingItemGroups.flatMap(\.barButtonItems).lazy
            .compactMap(\.primaryAction).first { $0.identifier == UIKitPageChrome.closeIdentifier }
    }

    /// The controller presented last over `root`.
    private static func topSheet(over root: UIViewController) -> UIViewController? {
        var top = root.presentedViewController
        while let next = top?.presentedViewController { top = next }
        return top
    }

    /// The menu a button on the bars the window shows opens, by its identifier.
    func barMenu(identified identifier: UIMenu.Identifier) -> UIMenu? {
        guard let window = runtime?.roster.windows.first?.1.window else { return nil }
        // The bar's menus, and the submenus under them: a button's behind the overflow is one of those.
        func within(_ menu: UIMenu) -> UIMenu? {
            menu.identifier == identifier ? menu : menu.children.lazy.compactMap { ($0 as? UIMenu).flatMap(within) }.first
        }
        func search(_ controller: UIViewController) -> UIMenu? {
            if let menu = Self.barItems(of: controller).compactMap(\.menu).lazy.compactMap(within).first { return menu }
            return controller.children.lazy.compactMap(search).first
        }
        return window.rootViewController.flatMap(search)
    }

    /// The bar's button whose action is `action`; nil for one behind an overflow.
    private func barButton(answering action: UIAction) -> UIBarButtonItem? {
        guard let window = runtime?.roster.windows.first?.1.window else { return nil }
        func search(_ controller: UIViewController) -> UIBarButtonItem? {
            // By the action's identifier: the bar's button may take an action of its own - its words alone, no picture.
            if let item = Self.barItems(of: controller).first(where: { $0.primaryAction?.identifier == action.identifier }) {
                return item
            }
            return controller.children.lazy.compactMap(search).first
        }
        return window.rootViewController.flatMap(search)
    }

    /// The bar's button whose menu is `menu`; nil for one behind an overflow.
    private func barButton(holding menu: UIMenu.Identifier) -> UIBarButtonItem? {
        guard let window = runtime?.roster.windows.first?.1.window else { return nil }
        func search(_ controller: UIViewController) -> UIBarButtonItem? {
            if let item = Self.barItems(of: controller).first(where: { $0.menu?.identifier == menu }) { return item }
            return controller.children.lazy.compactMap(search).first
        }
        return window.rootViewController.flatMap(search)
            ?? Self.toolbarViewItems(in: window).first { $0.menu?.identifier == menu }
    }

    /// The items of every toolbar standing in the window's content.
    private static func toolbarViewItems(in window: UIWindow) -> [UIBarButtonItem] {
        func search(_ view: UIView) -> [UIBarButtonItem] {
            ((view as? UIKitToolbarView)?.items ?? []) + view.subviews.flatMap(search)
        }
        return search(window)
    }

    /// The items on `controller`'s bars: at its top, and at its foot while its stack shows the toolbar.
    private static func barItems(of controller: UIViewController) -> [UIBarButtonItem] {
        let top = controller.navigationItem.leadingItemGroups + controller.navigationItem.trailingItemGroups
        let foot = controller.navigationController?.isToolbarHidden == false ? controller.toolbarItems ?? [] : []
        return top.flatMap(\.barButtonItems) + foot
    }

    /// Every action on the bars the window shows - its buttons', and its overflow menus' entries - and whether the
    /// user can take it.
    private func barActions() -> [(action: UIAction, enabled: Bool)] {
        guard let window = runtime?.roster.windows.first?.1.window else { return [] }
        var found: [(action: UIAction, enabled: Bool)] = []
        let take = { (items: [UIBarButtonItem]) in
            for item in items {
                if let action = item.primaryAction { found.append((action, item.isEnabled)) }
                for case let entry as UIAction in Self.overflowEntries(of: item.menu) {
                    found.append((entry, !entry.attributes.contains(.disabled)))
                }
            }
        }
        func search(_ controller: UIViewController) {
            take(Self.barItems(of: controller))
            controller.children.forEach(search)
        }
        window.rootViewController.map(search)
        take(Self.toolbarViewItems(in: window))
        return found
    }
}
