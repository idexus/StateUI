// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@_spi(Host) import StateUIConformance
@testable import StateUIWeb

/// The menus the page shows, as the user meets them: a view's opened by the mouse's other button, the window's
/// behind the bar's More, read as they stand open and each taken down after with Escape - and an item chosen with
/// a click, its submenus opened on the way.
/// Design: docs/design/host/conformance.md#the-driver
extension WebDriver {
    /// The menu open now, as `menu(of:)` says it.
    private static let saidOpen = """
        (function said(menu) {
          if (!menu) return '';
          const inner = [...menu.children].filter((c) => c.classList.contains('stateui-menu'));
          let k = 0;
          const flat = (n) => [...n.children].flatMap((c) => c.getAttribute('role') === 'group' ? flat(c)
            : c.classList.contains('stateui-menu-heading') ? [] : [c]);
          const entries = flat(menu);
          return entries.filter((c) => !c.classList.contains('stateui-menu')).map((c) => {
            if (c.getAttribute('role') === 'separator') return '-';
            const caption = (c.disabled ? '!' : '') + ([...c.querySelectorAll('span')].pop()?.textContent ?? '');
            return c.getAttribute('aria-haspopup') === 'menu' ? caption + '[' + said(inner[k++]) + ']' : caption;
          }).join(';');
        })([...document.querySelectorAll('.stateui-menu')].find((m) => m.matches(':popover-open') && !m.parentElement.closest('.stateui-menu')))
        """

    /// Whether the window's bar `e` shows its More, as its user sees it.
    private static let moreShown = "((m) => !!m && m.checkVisibility({ visibilityProperty: true }))(e.querySelector('\(more)'))"

    /// The open menu standing deepest - a submenu inside another - as `menu(of:)` says one.
    private static let saidDeepest = saidOpen.replacingOccurrences(
        of: "[...document.querySelectorAll('.stateui-menu')].find((m) => m.matches(':popover-open') && !m.parentElement.closest('.stateui-menu'))",
        with: "[...document.querySelectorAll('.stateui-menu')].filter((m) => m.matches(':popover-open')).pop()")

    func menu(of element: MountedElement) throws -> String {
        // A window whose bar shows no More offers its user no menu to open.
        if element.type == .window, try !WebBrowser.truth(Self.moreShown, on: bar(over: element)) { return "" }
        try open(menuOf: element)
        defer { press("Escape") }
        return try WebBrowser.evaluate(Self.saidOpen, on: 0) ?? ""
    }

    /// The menu open over the page now, as `menu(of:)` says one; nil where none is open.
    func shownMenu(over element: MountedElement) throws -> String? {
        let said = try WebBrowser.evaluate(Self.saidOpen, on: 0) ?? ""
        return said.isEmpty ? nil : said
    }

    /// The menu `button` opens, as `menu(of:)` says one: opened as its user opens it, then taken down.
    func buttonMenu(of button: MountedElement) throws -> String {
        guard ButtonMenu.opening(of: button) != .none else { throw DriverCannot("read the menu \(button.type.name) opens") }
        let behind = try open(menuOf: button, button: true)
        defer { for _ in 0...behind { press("Escape") } }
        return try WebBrowser.evaluate(behind > 0 ? Self.saidDeepest : Self.saidOpen, on: 0) ?? ""
    }

    /// The item `element` chosen from its menu, as the user does: the menu opened, each submenu on its way, the
    /// item clicked - and taken down where the item was out of reach.
    func choose(_ element: MountedElement) throws {
        let path = captions(to: element)
        guard let (anchor, button) = menuAnchor(of: element), !path.isEmpty else {
            throw DriverCannot(.activate, on: element)
        }
        let behind = try open(menuOf: anchor, button: button)
        for (depth, caption) in path.enumerated() {
            let item = try openItem(caption, depth: behind + depth)
            try click(item)
        }
        // An item out of reach leaves its menus open, and the user takes them down.
        let open = "[...document.querySelectorAll('.stateui-menu')].some((m) => m.matches(':popover-open'))"
        for _ in path {
            guard try WebBrowser.truth(open, on: 0) else { break }
            press("Escape")
        }
    }

    /// The rows of `picker`'s group in its menu, opened as the user opens it and left open: each row's button.
    private func openRows(of picker: MountedElement) throws -> [Int32] {
        guard let menu = picker.parent, let (anchor, button) = menuAnchor(of: picker),
              let group = menu.children.filter({ $0.type == .menuPicker }).firstIndex(where: { $0 === picker })
        else { throw DriverCannot("find \(picker.type.name) in its menu") }
        let behind = try open(menuOf: anchor, button: button)
        let path = captions(to: menu)
        for (depth, caption) in path.enumerated() { try click(try openItem(caption, depth: behind + depth)) }
        let menus = "[...document.querySelectorAll('.stateui-menu')].filter((m) => m.matches(':popover-open'))"
        let rows = "[...((m) => m ? [...m.querySelectorAll('.stateui-menu-choices')].filter((g) => g.closest('[role=menu]') === m)"
            + "[\(group)]?.children ?? [] : [])(\(menus)[\(behind + path.count)])]"
        let numbers = try WebBrowser.evaluate("\(rows).map((b) => stateui.numberOf(b)).join(',')", on: 0) ?? ""
        return numbers.split(separator: ",").compactMap { Int32($0) }
    }

    /// What a picker's group holds, as the rows of its open menu hold it: their words, the one checked, whether they
    /// can be chosen.
    func rowsHold(_ property: PropertyKey, on picker: MountedElement) throws -> MemberValue? {
        let rows = try openRows(of: picker)
        defer { for _ in 0...captions(to: picker.parent!).count { press("Escape") } }
        switch property {
        // Each row's words as assistive technology meets them: the name the browser's accessibility tree gives it.
        case .options: return .strings(try rows.map(metName(of:)))
        case .icons:
            return .values(try rows.map { try picture("e.querySelector('img')", on: $0) ?? .nothing })
        case .selectedIndex:
            return (try rows.firstIndex { try WebBrowser.truth("e.getAttribute('aria-checked') === 'true'", on: $0) } ?? -1)
                .memberValue
        case .isEnabled: return try rows.allSatisfy { try !WebBrowser.truth("e.disabled", on: $0) }.memberValue
        case .accessibilityIdentifier:
            guard let row = rows.first else { throw DriverCannot(reading: property, of: picker) }
            return try WebBrowser.evaluate("e.parentElement.dataset.identifier ?? null", on: row)?.memberValue
        default: throw DriverCannot(reading: property, of: picker)
        }
    }

    /// The name the browser's accessibility tree gives the node `e`, its role left off.
    private func metName(of e: Int32) throws -> String {
        try WebBrowser.run("e.dataset.stateuiAsked = ''", on: e)
        defer { try? WebBrowser.run("delete e.dataset.stateuiAsked", on: e) }
        let met = WebBrowser.ask([("accessible", .words("[data-stateui-asked]"))]) ?? ""
        return met.split(separator: " ", maxSplits: 1).dropFirst().first.map(String.init) ?? ""
    }

    /// The words a menu's heading labels its section with, as the browser's accessibility tree names the section.
    func headingHolds(_ property: PropertyKey, on heading: MountedElement) throws -> MemberValue? {
        guard property == .text, let menu = heading.parent, let (anchor, button) = menuAnchor(of: heading),
              let place = menu.children.filter({ $0.type == .menuHeading }).firstIndex(where: { $0 === heading })
        else { throw DriverCannot(reading: property, of: heading) }
        let behind = try open(menuOf: anchor, button: button)
        let path = captions(to: menu)
        defer { for _ in 0...path.count { press("Escape") } }
        for (depth, caption) in path.enumerated() { try click(try openItem(caption, depth: behind + depth)) }
        let menus = "[...document.querySelectorAll('.stateui-menu')].filter((m) => m.matches(':popover-open'))"
        let section = "((m) => m ? [...m.querySelectorAll('.stateui-menu-section')].filter((g) => g.closest('[role=menu]') === m)"
            + "[\(place)] : null)(\(menus)[\(behind + path.count)])"
        guard let node = try WebBrowser.number("((g) => g ? stateui.numberOf(g) : null)(\(section))", on: 0) else {
            throw DriverCannot(reading: property, of: heading)
        }
        return try metName(of: Int32(node)).memberValue
    }

    /// The row at `index` of `picker`'s group, held by its button in the menu opened now and left open: choosing it
    /// clicks that button, as the user's click does.
    func heldRow(_ index: Int, of picker: MountedElement) throws -> HeldRow {
        let rows = try openRows(of: picker)
        guard rows.indices.contains(index) else { throw DriverCannot(.choose(index), on: picker) }
        return HeldRow { [weak self] in try self?.click(rows[index]) }
    }

    /// What an item of a menu holds, read from its button as the open menu shows it.
    func menuItemHolds(_ property: PropertyKey, on element: MountedElement) throws -> MemberValue?? {
        let path = captions(to: element)
        guard let (anchor, button) = menuAnchor(of: element), !path.isEmpty else { return nil }
        let behind = try open(menuOf: anchor, button: button)
        defer { press("Escape") }
        for (depth, caption) in path.dropLast().enumerated() { try click(try openItem(caption, depth: behind + depth)) }
        let item = try openItem(path.last!, depth: behind + path.count - 1)
        switch property {
        // An item's words as assistive technology meets them: the name the browser's accessibility tree gives it.
        case .text: return .some(try metName(of: item).memberValue)
        case .isEnabled: return try (!WebBrowser.truth("e.disabled", on: item)).memberValue
        case ActionElementContract.role.token:
            let destructive = try WebBrowser.truth("e.hasAttribute('data-destructive')", on: item)
            return (destructive ? ActionRole.destructive : .normal).memberValue
        case .isOn: return try WebBrowser.truth("e.getAttribute('aria-checked') === 'true'", on: item).memberValue
        case .keyboardShortcut: return .some(try shortcut(on: item))
        case .accessibilityIdentifier: return .some(try WebBrowser.evaluate("e.dataset.identifier ?? null", on: item)?.memberValue)
        case .icon: return .some(try picture("e.querySelector('img')", on: item))
        default: return nil
        }
    }

    /// Opens the menu `element` offers: the window's behind the bar's More, a view's with the mouse's other button,
    /// a button's - where `button` - with a click where its click opens it, a split button's with a click on its arrow,
    /// a bar's button behind its bar's More as the submenu under its words. How many menus stand open before it.
    @discardableResult
    func open(menuOf element: MountedElement, button: Bool = false) throws -> Int {
        if element.type == .window {
            try click(try bar(over: element), part: Self.more)
            return 0
        }
        // A bar's button stands on the bar, or behind its More; a button among views as its own view.
        let node: Int32
        if element.type == .toolbarButton {
            guard let shown = try barButtons().first(where: { $0.item === element }) else {
                try openMore(holding: element)
                try click(try openItem(element.value(.text)?.string ?? "", depth: 0))
                return 1
            }
            node = shown.node
        } else {
            node = try self.view(of: element, reading: .layoutFrame).node
        }
        if button, ButtonMenu.opening(of: element) == .arrow {
            try click(node, part: ".stateui-split-arrow")
            return 0
        }
        let box = try box(of: node)
        let middle = Point(x: box.width / 2, y: box.height / 2)
        let pressed = button && ButtonMenu.opening(of: element) == .click ? "left" : "right"
        mouse("mousePressed", at: middle, in: box, button: pressed)
        mouse("mouseReleased", at: middle, in: box, button: pressed)
        return 0
    }

    /// Opens the More of the bar a bar's button `item` stands behind: the shown bar at the foot holding it there -
    /// one page of several showing theirs, or the page shown of a stack whose pages share it - or the window's bar.
    func openMore(holding item: MountedElement) throws {
        let holding = footToolbars(in: runtime?.runtime.tree.root).filter { $0.standsBehindForTesting(item) }
        let shown = "e.checkVisibility({ visibilityProperty: true })"
        if let foot = try holding.first(where: { try WebBrowser.truth(shown, on: $0.more.node) }) {
            return try click(foot.more)
        }
        try click(try bar(over: item), part: Self.more)
    }

    /// The button of the item `caption` in the menu open at `depth` - the outermost 0.
    func openItem(_ caption: String, depth: Int) throws -> Int32 {
        let menus = "[...document.querySelectorAll('.stateui-menu')].filter((m) => m.matches(':popover-open'))"
        let script = "((m) => m && [...m.children].find((c) => [...c.querySelectorAll('span')].pop()?.textContent === "
            + "\(WebBrowser.quoted(caption))))(\(menus)[\(depth)])"
        guard let node = try WebBrowser.number("((b) => b ? stateui.numberOf(b) : null)(\(script))", on: 0) else {
            throw DriverCannot("find \(caption) in a menu")
        }
        return Int32(node)
    }

    /// The captions from the menu an item stands in down to the item: each submenu's, then its own.
    private func captions(to element: MountedElement) -> [String] {
        var path: [String] = []
        var current: MountedElement? = element
        while let each = current, [.menuItem, .menuToggle, .menu].contains(each.type) {
            path.insert(each.value(.text)?.string ?? "", at: 0)
            current = each.parent
        }
        return path
    }

    /// What offers the menu an item stands in - the view a context menu is of, the button a button's menu is of, or
    /// the window of a menu bar - and whether it is a button's menu.
    private func menuAnchor(of element: MountedElement) -> (MountedElement, Bool)? {
        var current = element.parent
        while let each = current {
            if each.type == .contextMenu { return each.parent.map { ($0, false) } }
            if each.type == .buttonMenu { return each.parent.map { ($0, true) } }
            if each.type == .menuBar { return windowOf(each).map { ($0, false) } }
            current = each.parent
        }
        return nil
    }

    private func windowOf(_ element: MountedElement) -> MountedElement? {
        var current: MountedElement? = element
        while let each = current, each.type != .window { current = each.parent }
        return current
    }
}
