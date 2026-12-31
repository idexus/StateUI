// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// One of a page's actions: its words, its picture, whether it can be taken or destroys something, the identifier
/// automation finds it by, and what taking it does.
@MainActor
struct UIKitToolbarAction {
    let title: String
    let icon: HostPicture?
    let isEnabled: Bool
    let isDestructive: Bool
    let identifier: String?
    let perform: () -> Void

    /// The element of the item, which keeps the action UIKit was last handed.
    let element: UIKitElement?

    /// A setting's state, on or off; nil for an action.
    var isOn: Bool? = nil

    /// Whether it is words nobody chooses (`ToolbarLabel`).
    var isLabel = false

    /// The menu its button opens; nil for an action holding none.
    var menu: UIKitToolbarMenu? = nil

    /// Whether its picture stands on the bar (`MountedElement.showsActionPicture`); behind the overflow, an entry of
    /// its menu, it shows its picture as every entry there.
    var showsPicture = true

    /// Whether it is the bar's room, as wide as `roomWidth` says or, saying none, flexible.
    var isRoom = false
    var roomWidth: Double?

    /// What the bar's room is identified by.
    static let roomIdentifier = "stateui.toolbar.room"

    /// The bar's room: UIKit's own flexible space, or its fixed space `width` wide.
    static func room(width: Double?) -> UIKitToolbarAction {
        var room = UIKitToolbarAction(
            title: "", icon: nil, isEnabled: true, isDestructive: false, identifier: nil, perform: {}, element: nil)
        room.isRoom = true
        room.roomWidth = width
        return room
    }

    /// The bar's search, its field, and whether it always collapses; nil for another action.
    var search: (view: UIKitBarSearchView, collapses: Bool)?

    /// What stands the search on a toolbar the system stands none in; nil for another action.
    var searchHolder: UIKitBarSearchHolder? { search?.view.holder }

    /// The search of `element` a toolbar holds among its items, typed into `view`.
    static func search(_ view: UIKitBarSearchView, of element: UIKitElement, collapses: Bool) -> UIKitToolbarAction {
        var search = UIKitToolbarAction(
            title: "", icon: nil, isEnabled: view.takesInput, isDestructive: false, identifier: nil, perform: {},
            element: element)
        search.search = (view, collapses)
        return search
    }

    /// How tall a picture stands on a bar - the size a glass circle holds its symbol at, room around it - and on a
    /// bar made low by a phone on its side.
    static let glyphHeight = 20.0
    static let lowGlyphHeight = 18.0

    /// Its picture: one of the application's at a bar's icon size, else none.
    private var image: UIImage? { glyph(height: Self.glyphHeight) }

    private func glyph(height: Double) -> UIImage? {
        guard let icon, let glyph = UIKitRuntime.glyph(icon, height: height) else { return nil }
        guard case .icon = icon else { return glyph }
        return glyph.withRenderingMode(.alwaysTemplate)
    }

    static func submenu(_ entry: MenuEntry) -> UIKitToolbarAction {
        UIKitToolbarAction(
            title: entry.title, icon: entry.icon, isEnabled: entry.isEnabled, isDestructive: entry.isDestructive,
            identifier: entry.identifier, perform: {}, element: entry.element?.uiKit,
            menu: UIKitToolbarMenu(opening: .click, entries: entry.entries, inOverflow: entry.entries))
    }

    /// Everything its button shows and the element it answers: a bar keeps its buttons while its actions say the same.
    struct Said: Equatable {
        let title: String
        let icon: HostPicture?
        let isEnabled: Bool
        let isDestructive: Bool
        let identifier: String?
        let mount: UInt64?
        let isOn: Bool?
        var isLabel = false
        var opening: MenuOpening = .none
        var menu: [MenuEntry.Said] = []
        var inOverflow: [MenuEntry.Said]?
        var showsPicture = true
        var isRoom = false
        var roomWidth: Double?
        var search: ObjectIdentifier?
        var searchCollapses = false
        var searchIsOpened = false
    }

    var said: Said {
        Said(
            title: title, icon: icon, isEnabled: isEnabled, isDestructive: isDestructive, identifier: identifier,
            mount: element?.element.mount, isOn: isOn, isLabel: isLabel, opening: menu?.opening ?? .none,
            menu: menu?.entries.map(\.said) ?? [], inOverflow: menu?.inOverflow?.map(\.said),
            showsPicture: showsPicture, isRoom: isRoom, roomWidth: roomWidth,
            search: search.map { ObjectIdentifier($0.view) }, searchCollapses: search?.collapses == true)
    }

    /// A button of the bar, in `tint` - a painted bar's words, nil for the bar's own - or red where it destroys
    /// something.
    func barItem(tint: UIColor?) -> UIBarButtonItem {
        if let item = searchHolder?.item {
            // On a toolbar the system stands no search in: a view of the toolbar's own.
            return item
        }
        if isRoom {
            let room: UIBarButtonItem = roomWidth.map { .fixedSpace(CGFloat($0)) } ?? .flexibleSpace()
            room.identifier = Self.roomIdentifier
            return room
        }
        if isLabel { return labelItem(tint: tint) }
        let item: UIBarButtonItem
        if let menu {
            // Its tap opens the menu where the button has no click of its own, else holding it does: UIKit's bar
            // offers no arrow part, so a split stands as held.
            // Design: docs/design/platforms/uikit/pages.md#the-bar
            let opened = UIKitMenus.menu(menu.entries, identifier: element?.menuIdentifier)
            item = menu.opening == .click
                ? UIBarButtonItem(title: title, image: showsPicture ? image : nil, primaryAction: nil, menu: opened)
                : UIBarButtonItem(primaryAction: barAction, menu: opened)
        } else {
            item = UIBarButtonItem(primaryAction: barAction)
        }
        item.landscapeImagePhone = showsPicture ? glyph(height: Self.lowGlyphHeight) : nil
        item.isEnabled = isEnabled
        item.accessibilityIdentifier = identifier
        item.tintColor = self.tint(tint)
        // A setting is UIKit's two-state button, selected while on. The tree alone turns it: UIKit leaves a bar's item as it
        // stands when it is chosen.
        if let isOn {
            item.changesSelectionAsPrimaryAction = true
            item.isSelected = isOn
        }
        return item
    }

    /// The public bar item whose frame measures this action. It holds no handler or application element.
    func measuringItem() -> UIBarButtonItem {
        if isRoom { return .fixedSpace(CGFloat(roomWidth ?? 0)) }
        if let search { return UIKitBarSearchHolder.measured(collapses: search.collapses) }
        if isLabel {
            let item = UIBarButtonItem(customView: UIKitBarLabel(title, image: image))
            item.hidesSharedBackground = true
            return item
        }
        let item = UIBarButtonItem(title: title, image: showsPicture ? image : nil, target: nil, action: nil)
        item.isEnabled = isEnabled
        if let isOn {
            item.changesSelectionAsPrimaryAction = true
            item.isSelected = isOn
        }
        return item
    }

    /// Words on the bar: its picture and words standing on the bar itself, in `tint` or the secondary color of words.
    private func labelItem(tint: UIColor?) -> UIBarButtonItem {
        let label = UIKitBarLabel(title, image: image)
        label.tint(tint)
        label.accessibilityIdentifier = identifier
        element?.barLabel = label
        let item = UIBarButtonItem(customView: label)
        item.accessibilityIdentifier = identifier
        item.hidesSharedBackground = true
        return item
    }

    /// The color its button stands in: red where it destroys something, else `tint`.
    func tint(_ tint: UIColor?) -> UIColor? {
        isDestructive ? .systemRed : tint
    }

    /// Its entry behind the bar's overflow: its action, or, offering a menu there, a submenu under its words - known
    /// by the identifier its menu on the bar takes, as it stands in one place at a time.
    var overflowEntry: UIMenuElement {
        menu?.inOverflow.map {
            UIKitMenus.menu($0, title: title, image: image, identifier: element?.menuIdentifier, inReach: isEnabled)
        } ?? menuAction
    }

    /// The menu behind a bar's overflow: each group a section of it, a line between two.
    static func overflowMenu(_ sections: [[UIKitToolbarAction]]) -> UIMenu {
        UIMenu(children: sections.map { UIMenu(options: .displayInline, children: $0.map(\.overflowEntry)) })
    }

    /// An entry of a menu. Its handler takes `perform` alone: the element keeps the action, which would keep the element
    /// and its menu's entries taking the whole action.
    var menuAction: UIAction { action(image: image) }

    /// The action its button on the bar takes: its picture there only where it shows one.
    private var barAction: UIAction { action(image: showsPicture ? image : nil) }

    /// The action of its words and `image`, as a menu's entry or the bar's button takes it.
    private func action(image: UIImage?) -> UIAction {
        let action = UIAction(title: title, image: image, identifier: element?.actionIdentifier) { [perform] _ in
            perform()
        }
        var attributes: UIMenuElement.Attributes = []
        if !isEnabled { attributes.insert(.disabled) }
        if isDestructive { attributes.insert(.destructive) }
        action.attributes = attributes
        if let isOn { action.state = isOn ? .on : .off }
        action.accessibilityIdentifier = identifier
        element?.menuAction = action
        return action
    }
}

/// The menu a bar's button opens: how it opens, its entries, and what it offers behind the overflow (`ButtonMenu`).
struct UIKitToolbarMenu {
    let opening: MenuOpening
    let entries: [MenuEntry]
    let inOverflow: [MenuEntry]?
}
#endif
