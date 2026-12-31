// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Android
import CStateUIAndroid
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAndroid
@_spi(Host) import StateUIConformance

/// Android's own menus as the driver meets them: a stack's bar - its actions, and the page's menus behind its
/// overflow - and a view's context menu, opened as the user opens it. An entry is read and chosen by its item's
/// id, never by its words.
/// Design: docs/design/platforms/android/conformance.md#menus
extension AndroidDriver {
    /// The menus `element` offers: a window's, those on the bar of the stack showing its visible page; a view's,
    /// its context menu.
    func menu(of element: MountedElement) throws -> String {
        if element.type == .window {
            guard let bar = Self.visibleBar(of: element) else { return "" }
            return Self.said(Self.menu(of: bar), menusOnly: true)
        }
        guard let view = (element.native as? AndroidElement)?.view,
              element.children.contains(where: { $0.type == .contextMenu })
        else { throw DriverCannot("read the menu of \(element.type.name)") }
        let menu = TestMenus.empty()
        view.opensMenu(menu.reference)
        return Self.said(menu, menusOnly: false)
    }

    /// The context menu the driver opened, while Android holds it open - written as it opened; nil once Android
    /// closed it.
    func shownMenu(over element: MountedElement) throws -> String? {
        Java.callStaticBool(Self.testMenus, Self.contextMenuOpen) ? openedMenu : nil
    }

    /// The menu Android's button standing for `button` pops up, written as it opens - a bar's button, the submenu of
    /// its bar's menu holding its entries.
    func buttonMenu(of button: MountedElement) throws -> String {
        if button.type == .toolbarButton {
            var root = button
            while let parent = root.parent { root = parent }
            guard let bar = Self.bars(in: root).first(where: { $0.items.contains { $0 === button } }),
                  let place = ButtonMenu.entries(of: button).lazy
                      .compactMap({ ($0.element?.native as? AndroidElement)?.menuPlace }).first
            else { throw DriverCannot("read the menu \(button.type.name) opens") }
            let menu = Self.menu(of: bar)
            return withExtendedLifetime(menu) {
                Java.frame {
                    Java.callStaticObject(Self.testMenus, Self.saidHolding, .object(menu.reference), .int(Int32(place + 1)))
                        .map { Java.text($0) }
                }
            } ?? ""
        }
        guard let view = (button.native as? AndroidElement)?.view as? AndroidButtonView, let write = view.writeMenu
        else { throw DriverCannot("read the menu \(button.type.name) opens") }
        let menu = TestMenus.empty()
        write(menu.reference)
        return Self.said(menu, menusOnly: false)
    }

    /// A menu's entry or a bar's action chosen as a touch chooses it: nothing where it cannot be chosen.
    func choose(_ element: MountedElement) throws {
        let (menu, id) = try nativeItem(element)
        _ = Java.callStaticBool(Self.testMenus, Self.chooseById, .object(menu.reference), .int(id))
    }

    /// The bar `page` shows, as Android lays it out: its actions in its menu's order, each run of one group a
    /// group, then the entries behind its overflow. Android's bar has no leading side.
    func bar(of page: MountedElement, at edge: ToolbarEdge) throws -> String {
        let foot = ((page.native as? AndroidElement)?.view as? AndroidPageView)?.toolbar
        if edge == .bottom, foot == nil { return BarTranscript.said(leading: [], trailing: [], overflow: []) }
        guard let bar = edge == .bottom ? foot : Self.bar(over: page) else {
            return BarTranscript.said(leading: [], trailing: [], overflow: [])
        }
        return Self.said(bar)
    }

    /// The bar a toolbar standing in content shows: its own, read as a page's is.
    func toolbar(_ toolbar: MountedElement) throws -> String {
        guard let bar = (toolbar.native as? AndroidElement)?.view as? AndroidBarView else {
            throw DriverCannot("read the bar \(toolbar.type.name) shows")
        }
        return Self.said(bar)
    }

    /// What `bar` shows, as Android lays it out.
    private static func said(_ bar: AndroidBarView) -> String {
        var (groups, overflow, group): ([[String]], [String], Int32?) = ([], [], nil)
        for entry in Self.laidOut(bar) {
            guard let item = bar.items.first(where: { ($0.native as? AndroidElement)?.menuPlace == Int(entry.id) - 1 })
            else { continue }
            let word = BarTranscript.word(item, enabled: entry.enabled)
            if !entry.onBar {
                overflow.append(word)
            } else if entry.group == group, !groups.isEmpty {
                groups[groups.count - 1].append(word)
            } else {
                groups.append([word])
                group = entry.group
            }
        }
        return BarTranscript.said(leading: [], trailing: groups, overflow: overflow)
    }

    /// What a menu's entry or a bar's action holds, as Android's item holds it.
    func itemHolds(_ property: PropertyKey, _ element: MountedElement) throws -> MemberValue? {
        if property == .shows {
            var root = element
            while let parent = root.parent { root = parent }
            guard let bar = Self.bars(in: root).first(where: { $0.items.contains { $0 === element } }),
                  let place = (element.native as? AndroidElement)?.menuPlace,
                  let entry = Self.laidOut(bar).first(where: { $0.id == Int32(place + 1) })
            else { throw DriverCannot(reading: property, of: element) }
            // Words beside a picture, asked on a narrow screen, which Android leaves out.
            if !entry.words, element.value(.shows).flatMap(TextAndIconShown.init(memberValue:)) == .textAndIcon,
               element.value(.icon) != nil, Self.screenWidth() < 480 {
                throw DriverCannot(
                    "read an action's words beside its picture",
                    because: "Android shows them on a screen 480 points wide or more, and this one is narrower")
            }
            let pictured = try itemHolds(.icon, element).map { $0 != MemberValue.nothing } ?? false
            return TextAndIconReading.said(text: entry.words, icon: pictured)
        }
        let (menu, id) = try nativeItem(element)
        let held = Java.frame {
            Java.callStaticObject(
                Self.testMenus, Self.heldById, .object(TestContext.context.reference), .object(menu.reference), .int(id)
            ).map { Java.text($0) }
        }
        guard let lines = held?.split(separator: "\n", omittingEmptySubsequences: false), lines.count == 7 else {
            throw DriverCannot(reading: property, of: element)
        }
        switch property {
        case .text: return String(lines[0]).memberValue
        case .isEnabled: return (lines[1] == "1").memberValue
        case ActionElementContract.role.token: return (lines[2] == "1" ? ActionRole.destructive : .normal).memberValue
        case .isOn: return (lines[4] == "1").memberValue
        case .keyboardShortcut:
            guard let key = Int32(lines[5]), key != 0, let meta = Int32(lines[6]) else { return MemberValue.nothing }
            return AndroidShortcuts.shortcut(code: 0, character: key, meta: meta)?.memberValue
        case .icon:
            // The picture whose pixels the item shows, of those the cases give; nil for none of them.
            let shown = Self.pictures.first { name in
                guard let picture = AndroidPictures.bitmap(.file(name)) else { return false }
                return Java.callStaticBool(
                    Self.testMenus, Self.showsPicture, .object(menu.reference), .int(id), .object(picture.reference))
            }
            return shown.map { .string($0) }
        default: throw DriverCannot(reading: property, of: element)
        }
    }

    /// What a picker's group holds, as the rows of its menu opened afresh hold it: their words, the one checked,
    /// whether they can be chosen.
    func rowsHold(_ property: PropertyKey, _ picker: MountedElement) throws -> MemberValue? {
        let (menu, ids) = try nativeRows(picker)
        let rows = try ids.map { id -> [Substring] in
            let held = Java.frame {
                Java.callStaticObject(
                    Self.testMenus, Self.heldById, .object(TestContext.context.reference), .object(menu.reference),
                    .int(id)
                ).map { Java.text($0) }
            }
            guard let lines = held?.split(separator: "\n", omittingEmptySubsequences: false), lines.count == 7 else {
                throw DriverCannot(reading: property, of: picker)
            }
            return lines
        }
        switch property {
        case .options: return .strings(rows.map { String($0[0]) })
        case .selectedIndex: return (rows.firstIndex { $0[4] == "1" } ?? -1).memberValue
        case .isEnabled: return rows.allSatisfy { $0[1] == "1" }.memberValue
        default: throw DriverCannot(reading: property, of: picker)
        }
    }

    /// The row at `index` of `picker`'s group, held by the item of its menu opened now: choosing it touches that
    /// item, as the user's touch does.
    func heldRow(_ index: Int, of picker: MountedElement) throws -> HeldRow {
        let (menu, ids) = try nativeRows(picker)
        guard ids.indices.contains(index) else { throw DriverCannot(.choose(index), on: picker) }
        return HeldRow { _ = Java.callStaticBool(Self.testMenus, Self.chooseById, .object(menu.reference), .int(ids[index])) }
    }

    /// The context menu or the button's menu holding `picker`, opened afresh - a bar's button's, the bar's own menu -
    /// and its rows' ids there.
    private func nativeRows(_ picker: MountedElement) throws -> (menu: JavaObject, ids: [Int32]) {
        var each = picker.parent
        while let slot = each, slot.type != .contextMenu, slot.type != .buttonMenu { each = slot.parent }
        guard let slot = each, let holder = slot.parent else { throw DriverCannot("find \(picker.type.name) in its menu") }
        guard let view = (holder.native as? AndroidElement)?.view else {
            var root = picker
            while let parent = root.parent { root = parent }
            let places = (picker.native as? AndroidElement)?.menuRowPlaces ?? []
            for bar in Self.bars(in: root) where bar.items.contains(where: { $0 === holder }) {
                return (Self.menu(of: bar), places.map { Int32($0 + 1) })
            }
            throw DriverCannot("find \(picker.type.name) in its menu")
        }
        let menu = TestMenus.empty()
        if slot.type == .buttonMenu {
            (view as? AndroidButtonView)?.writeMenu?(menu.reference)
        } else {
            view.opensMenu(menu.reference)
        }
        let places = (picker.native as? AndroidElement)?.menuRowPlaces ?? []
        return (menu, places.map { Int32($0 + 1) })
    }

    /// The native menu `element` stands in and its item's id: the context menu or the button's menu of the view
    /// holding it, opened afresh, else the bar whose items it is among.
    private func nativeItem(_ element: MountedElement) throws -> (menu: JavaObject, id: Int32) {
        var each = element.parent
        while let slot = each, slot.type != .contextMenu, slot.type != .buttonMenu { each = slot.parent }
        if let slot = each, let holder = slot.parent, let view = (holder.native as? AndroidElement)?.view {
            let menu = TestMenus.empty()
            if slot.type == .buttonMenu {
                (view as? AndroidButtonView)?.writeMenu?(menu.reference)
            } else {
                view.opensMenu(menu.reference)
            }
            guard let place = (element.native as? AndroidElement)?.menuPlace else {
                throw DriverCannot("find \(element.type.name) in its menu")
            }
            return (menu, Int32(place + 1))
        }
        var root = element
        while let parent = root.parent { root = parent }
        for bar in Self.bars(in: root) where bar.items.contains(where: { $0 === element }) {
            guard let place = (element.native as? AndroidElement)?.menuPlace else { break }
            return (Self.menu(of: bar), Int32(place + 1))
        }
        throw DriverCannot("find \(element.type.name) on a bar or in a menu")
    }

    /// The bar over the page the user sees in `window`, its top sheet's where one stands; nil where none does.
    private static func visibleBar(of window: MountedElement) -> AndroidBarView? {
        let shown = (window.native as? AndroidElement)?.host?.runtime.tree.presentedSheets(in: window).last
            ?? window.children.first { NodeType.pageTypes.contains($0.type) }
        return shown?.visiblePage.flatMap(bar(over:))
    }

    /// The bars of every stack and column under `root`, and every page's own: at its top and at its foot.
    static func bars(in root: MountedElement) -> [AndroidBarView] {
        let view = (root.native as? AndroidElement)?.view
        let split = (view as? AndroidSidebarView).map { [$0.drawer.bar] + ($0.framesDetail ? [$0.detailColumn.bar] : []) }
        let page = (view as? AndroidPageView).map { [$0.actionBar, $0.toolbar].compactMap { $0 } }
        let standing = (view as? AndroidBarView).flatMap { $0.standsInContent ? [$0] : nil }
        let own = (view as? AndroidNavigationStackView).map { [$0.bar] } ?? split ?? page ?? standing ?? []
        return own + (root.children + root.slots).flatMap(bars(in:))
    }

    /// Whether `view` stands in the activity's window: a bar's search behind its magnifier does not.
    static func isInWindow(_ view: AndroidView) -> Bool {
        Java.callBool(view.reference, JavaAPI.isAttachedToWindow)
    }

    /// Opens the bar's search holding `field` as a press on its magnifier does; whether a bar held it and opened.
    static func openSearch(holding field: AndroidView, of search: MountedElement) -> Bool {
        guard let window = search.enclosing(type: .window), let bar = bars(in: window).first(where: { $0.search === field })
        else { return false }
        return Java.frame {
            let find = Java.method(Java.findClass("android/view/Menu"), "findItem", "(I)Landroid/view/MenuItem;")
            let expand = Java.method(Java.findClass("android/view/MenuItem"), "expandActionView", "()Z")
            guard let menu = Java.callObject(bar.reference, TestMenus.getMenu),
                  let item = Java.callObject(menu, find, .int(Int32.max)) else { return false }
            return Java.callBool(item, expand)
        }
    }

    /// The bar over `page`: its own, its stack's, else its sidebar view's column's - the sidebar's, or the detail's own; nil
    /// for none, as over a sheet's page in no stack.
    static func bar(over page: MountedElement) -> AndroidBarView? {
        if let own = ((page.native as? AndroidElement)?.view as? AndroidPageView)?.actionBar { return own }
        var (child, each) = (page, page.parent)
        while let found = each, found.type != .sheet {
            let view = (found.native as? AndroidElement)?.view
            if let stack = view as? AndroidNavigationStackView { return stack.bar }
            if let split = view as? AndroidSidebarView {
                if found.arrangedChildren.first === child { return split.drawer.bar }
                return split.framesDetail ? split.detailColumn.bar : nil
            }
            (child, each) = (found, found.parent)
        }
        return nil
    }

    /// The bar's entries as Android lays them out (`TestMenus.laidOut`), in its menu's order.
    static func laidOut(_ bar: AndroidBarView) -> [(id: Int32, group: Int32, onBar: Bool, words: Bool, enabled: Bool)] {
        let menu = menu(of: bar)
        let said = withExtendedLifetime(menu) {
            Java.frame {
                Java.callStaticObject(testMenus, laidOutBar, .object(bar.reference), .object(menu.reference))
                    .map { Java.text($0) }
            }
        } ?? ""
        return said.split(separator: "\n").compactMap { line in
            let numbers = line.split(separator: " ").compactMap { Int32($0) }
            guard numbers.count == 5 else { return nil }
            return (numbers[0], numbers[1], numbers[2] == 1, numbers[3] == 1, numbers[4] == 1)
        }
    }

    /// The screen's width in points, as the configuration Android chooses resources by says it.
    private static func screenWidth() -> Int32 {
        Java.frame {
            let resources = Java.callObject(TestContext.window.reference, JavaAPI.getResources)!
            let configuration = Java.callObject(resources, getConfiguration)!
            return Java.int(configuration, screenWidthDp)
        }
    }

    private static let getConfiguration = Java.method(
        JavaAPI.resources, "getConfiguration", "()Landroid/content/res/Configuration;")
    private static let screenWidthDp = Java.field(
        Java.findClass("android/content/res/Configuration"), "screenWidthDp", "I")

    /// The menu `bar` holds its items in.
    private static func menu(of bar: AndroidBarView) -> JavaObject {
        JavaObject(Java.callObject(bar.reference, TestMenus.getMenu)!)
    }

    /// `menu` as the conformance suite writes a menu (`TestMenus.said`).
    private static func said(_ menu: JavaObject, menusOnly: Bool) -> String {
        Java.frame {
            Java.callStaticObject(testMenus, saidMenu, .object(menu.reference), .bool(menusOnly)).map { Java.text($0) }
        } ?? ""
    }

    static let testMenus = Java.findClass("stateui/android/test/TestMenus")
    static let showContextMenu = Java.staticMethod(testMenus, "showContextMenu", "(Landroid/view/View;)Z")
    private static let contextMenuOpen = Java.staticMethod(testMenus, "contextMenuOpen", "()Z")
    static let showsMenuArrow = Java.staticMethod(testMenus, "showsMenuArrow", "(Landroid/view/View;)Z")
    private static let saidMenu = Java.staticMethod(testMenus, "said", "(Landroid/view/Menu;Z)Ljava/lang/String;")
    private static let saidHolding = Java.staticMethod(
        testMenus, "saidHolding", "(Landroid/view/Menu;I)Ljava/lang/String;")
    private static let laidOutBar = Java.staticMethod(
        testMenus, "laidOut", "(Landroid/view/ViewGroup;Landroid/view/Menu;)Ljava/lang/String;")
    private static let chooseById = Java.staticMethod(testMenus, "choose", "(Landroid/view/Menu;I)Z")
    static let dimsAPicture = Java.staticMethod(testMenus, "dimsAPicture", "(Landroid/view/ViewGroup;)Z")
    private static let showsPicture = Java.staticMethod(
        testMenus, "shows", "(Landroid/view/Menu;ILandroid/graphics/Bitmap;)Z")
    private static let heldById = Java.staticMethod(
        testMenus, "held", "(Landroid/content/Context;Landroid/view/Menu;I)Ljava/lang/String;")
}
