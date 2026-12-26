// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A menu as the page shows one: the host layer's walk of its entries (`MenuEntry`) as a popover over everything -
/// an item a button, a separator a line, a submenu a button opening its own popover beside it, a picker's group a
/// group of radio items, a heading a group labelled with its words holding its section - which a click beside
/// it or Escape takes down, as does choosing an item, which then hears it chosen, and any element an entry stands
/// for leaving.
/// Design: docs/design/platforms/web/pages.md#menus
@MainActor
final class WebMenu {
    private let popover = WebDOMView(tag: "div")

    /// How many entries stand in the menu, and every element it made, which it lets go of as it goes.
    private var placed = 0
    private var owned: [WebDOMView] = []
    private var submenus: [WebMenu] = []

    /// The group a heading opened, which the entries after it stand in up to a line.
    private var section: WebDOMView?

    /// The menu this one stands in, which choosing an item takes down whole.
    private weak var parent: WebMenu?

    /// Whether everything the menu made is let go of.
    private var released = false

    /// The menus open now, each held until it goes; a menu inside one is held by it.
    private static var open: [ObjectIdentifier: WebMenu] = [:]

    /// The page its view or its bar stands on, or the one in front as it opened for one on no page of its own. Never the view:
    /// one shown while it has the focus or the pointer hides as its menu takes them.
    private weak var page: MountedElement?
    private var stoodOnAPage = false

    /// Whether it opened on a page that has left, or is out of sight.
    private var lostItsPage: Bool {
        stoodOnAPage && (page?.lifecycle != .active || page?.standsInSight != true)
    }

    /// Takes down each menu whose page is out of sight now.
    static func hideCovered() {
        open.values.sorted { $0.popover.node > $1.popover.node }.filter(\.lostItsPage).forEach { $0.takeDown() }
    }

    /// A menu of `entries`; one of none shows nothing.
    init(_ entries: [MenuEntry], in parent: WebMenu? = nil) {
        self.parent = parent
        popover.attribute("class", "stateui-menu")
        popover.attribute("popover", "auto")
        popover.attribute("role", "menu")
        popover.attribute("tabindex", "-1")
        for entry in entries { add(entry) }
        popover.hear(.closed) { [weak self] in self?.closed() }
    }

    var isEmpty: Bool { placed == 0 }

    /// Shows the menu of `source` - a view, or the page or toolbar a bar's stands on - under `anchor`'s view, or at `point` in
    /// the window.
    func show(under anchor: WebDOMView? = nil, at point: Point = Point(x: 0, y: 0), of source: MountedElement? = nil) {
        guard !isEmpty else { return }
        // Its button, pressed while its menu stood open, closed it.
        if let anchor, WebRelay.pressClosed(anchor.node) { return }
        // A view gone, out of sight or on its way there is under no hand: a finger held on it as it went opens nothing.
        if let source, !source.isUnderTheHand { return }
        // One in a sheet, on no page of its own there, goes by the page in front: the page under the sheet is out of sight.
        var each = source
        while let element = each, element.type != .page, element.type != .sheet { each = element.parent }
        page = each?.type == .page ? each : WebRuntime.shared?.roster.controllers.first?.shownWindow.frontPage
        stoodOnAPage = page != nil
        guard !lostItsPage else { return }
        Self.open[ObjectIdentifier(self)] = self
        WebRelay.insert(popover.node, into: WebRelay.body, at: 0)
        WebRelay.showPopover(popover.node, under: anchor?.node ?? 0, at: point)
        // The keyboard comes to the menu, where the arrows go through its items.
        _ = WebRelay.focus(popover.node)
    }

    private func add(_ entry: MenuEntry) {
        // The menu goes as the element an entry stands for leaves - an item's or a submenu's: no entry acts for an
        // element gone, and a submenu of the system's entries alone goes with its menu.
        (entry.element?.native as? WebElement)?.menuShown = self
        switch entry.kind {
        case .separator:
            section = nil
            guard placed > 0 else { return }
            let line = WebDOMView(tag: "div")
            line.attribute("role", "separator")
            place(line)
        case .item:
            let button = item(entry)
            button.listen("click") { [weak self] in
                guard let self, entry.isEnabled else { return }
                takeDown()
                if let command = entry.edit { return WebRelay.edit(command) }
                (entry.element?.native as? WebElement)?.choose()
            }
        case .submenu:
            let button = item(entry)
            button.attribute("aria-haspopup", "menu")
            let inner = WebMenu(entry.entries, in: self)
            submenus.append(inner)
            WebRelay.insert(inner.popover.node, into: popover.node, at: Int(Int32.max))
            button.listen("click") { [weak button, weak inner] in
                guard let button, let inner, !inner.isEmpty else { return }
                WebRelay.showPopover(inner.popover.node, under: button.node, beside: true)
            }
        case .heading:
            let group = WebDOMView(tag: "div")
            group.attribute("role", "group")
            group.attribute("class", "stateui-menu-section")
            group.attribute("aria-label", entry.title)
            let words = WebDOMView(tag: "div")
            words.attribute("class", "stateui-menu-heading")
            words.attribute("aria-hidden", "true")
            WebRelay.setText(words.node, entry.title)
            WebRelay.insert(words.node, into: group.node, at: 0)
            owned.append(words)
            place(group)
            section = group
        case .choices:
            let group = WebDOMView(tag: "div")
            group.attribute("role", "group")
            group.attribute("class", "stateui-menu-choices")
            group.attribute("data-identifier", entry.identifier)
            place(group)
            for each in entry.entries {
                if case .option(let option) = each.kind { row(each, option, in: group) }
            }
        case .option(let option):
            row(entry, option, in: nil)
        }
    }

    /// Stands the picture of `entry` on its `button`, then its words.
    private func show(_ entry: MenuEntry, on button: WebDOMView) {
        if let icon = entry.icon {
            let picture = WebImageView()
            picture.apply(picture: icon, aspect: .fit)
            WebRelay.insert(picture.node, into: button.node, at: 0)
            owned.append(picture)
        }
        let words = WebDOMView(tag: "span")
        WebRelay.setText(words.node, entry.title)
        WebRelay.insert(words.node, into: button.node, at: entry.icon == nil ? 0 : 1)
        owned.append(words)
    }

    /// A row of a picker's group: the document's radio item, checked for the selected option, which tells the picker
    /// its row was chosen.
    private func row(_ entry: MenuEntry, _ option: MenuOption, in group: WebDOMView?) {
        let button = WebDOMView(tag: "button")
        button.attribute("type", "button")
        button.attribute("role", "menuitemradio")
        button.attribute("aria-checked", entry.isOn == true ? "true" : "false")
        button.attribute("disabled", entry.isEnabled ? nil : "")
        show(entry, on: button)
        if let group {
            WebRelay.insert(button.node, into: group.node, at: Int(Int32.max))
            owned.append(button)
        } else {
            place(button)
        }
        button.listen("click") { [weak self] in
            guard let self, entry.isEnabled else { return }
            takeDown()
            (entry.element?.native as? WebElement)?.choose(option)
        }
    }

    /// A button for an entry: its picture, its caption, whether it can be chosen, whether it destroys something.
    private func item(_ entry: MenuEntry) -> WebDOMView {
        let button = WebDOMView(tag: "button")
        button.attribute("type", "button")
        // An item standing checked or not is the document's checkbox item, its mark drawn before its words.
        button.attribute("role", entry.isOn == nil ? "menuitem" : "menuitemcheckbox")
        button.attribute("aria-checked", entry.isOn.map { $0 ? "true" : "false" })
        button.attribute("data-identifier", entry.identifier)
        button.attribute("data-destructive", entry.isDestructive ? "" : nil)
        button.attribute("disabled", entry.isEnabled ? nil : "")
        show(entry, on: button)
        if let shortcut = entry.keyboardShortcut {
            // Shown at the item's end; assistive technology hears it from `aria-keyshortcuts`.
            button.attribute("aria-keyshortcuts", WebShortcuts.spelled(shortcut, onApple: WebRelay.onApple))
            let keys = WebDOMView(tag: "kbd")
            keys.attribute("aria-hidden", "true")
            WebRelay.setText(keys.node, WebShortcuts.shown(shortcut, onApple: WebRelay.onApple))
            WebRelay.insert(keys.node, into: button.node, at: entry.icon == nil ? 1 : 2)
            owned.append(keys)
        }
        place(button)
        return button
    }

    private func place(_ part: WebDOMView) {
        if let section {
            WebRelay.insert(part.node, into: section.node, at: Int(Int32.max))
        } else {
            WebRelay.insert(part.node, into: popover.node, at: placed)
        }
        placed += 1
        owned.append(part)
    }

    /// Takes down the menu this one stands in, whole: one shown for a view goes as the view leaves.
    func takeDown() {
        guard let parent else { return WebRelay.hidePopover(popover.node) }
        parent.takeDown()
    }

    /// The menu went: everything in it lets go, and it is held no more.
    private func closed() {
        guard parent == nil else { return }
        release()
        Self.open[ObjectIdentifier(self)] = nil
    }

    private func release() {
        guard !released else { return }
        released = true
        for submenu in submenus { submenu.release() }
        for part in owned { part.release() }
        popover.release()
    }

    /// A menu never shown - one of no entries - lets go as nobody holds it.
    isolated deinit {
        release()
    }
}
