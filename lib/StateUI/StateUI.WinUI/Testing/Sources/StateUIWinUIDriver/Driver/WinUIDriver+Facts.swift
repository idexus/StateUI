// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIWinUI
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWinUI
@_spi(Host) import StateUIConformance

/// The facts the WinUI driver reads besides a member: a menu as WinUI holds it, the keyboard, where a press lands,
/// the dialog showing, what the screen reader was told, what is drawn, the log, and what is kept.
extension WinUIDriver {
    func start(clock: DriverClock?, application: @escaping @MainActor () -> any Application) throws -> MountedTree {
        written.listen()
        let runtime = WinUIRuntime.running(clock: clock, application: application)
        self.runtime = runtime
        return runtime.runtime.tree
    }

    func menu(of element: MountedElement) throws -> String {
        if element.type == .window { return try window(of: element).menuBar.menus }
        guard let view = (element.native as? WinUIElement)?.view else { throw DriverCannot("read the menu of \(element.type.name)") }
        // The context menu alone: a button's flyout stands beside it (`buttonMenu(of:)`).
        return WinUIStrings.read { stateui_winui_context_menu(view.handle, $0, $1) }
    }

    /// The menu the driver opened last, while WinUI holds it open; nil once it closed.
    func shownMenu(over element: MountedElement) throws -> String? {
        let said = WinUIStrings.read { stateui_winui_menu_shown($0, $1) }
        return said.isEmpty ? nil : said
    }

    /// The flyout the WinUI button standing for `button` opens, or the context menu it holds - a bar's button, its
    /// button's on the title bar or on the bar at its page's foot, or its submenu behind either's "more".
    func buttonMenu(of button: MountedElement) throws -> String {
        if button.type == .toolbarButton, let (foot, place) = footPlace(of: button) {
            return WinUIStrings.read { stateui_winui_bottom_toolbar_action_menu(foot.handle, Int32(place), $0, $1) }
        }
        if button.type == .toolbarButton {
            let titleBar = try window(of: button).titleBar
            guard let place = try actionPlace(of: button) else { throw DriverCannot("read the menu \(button.type.name) opens") }
            return WinUIStrings.read { stateui_winui_title_bar_action_menu(titleBar.handle, Int32(place), $0, $1) }
        }
        guard let view = (button.native as? WinUIElement)?.view as? WinUIButtonView, view.opening != .none else {
            throw DriverCannot("read the menu \(button.type.name) opens")
        }
        return view.menus
    }

    func focused(_ element: MountedElement) throws -> Bool {
        try checkLayout()
        guard let view = (element.native as? WinUIElement)?.view else { throw DriverCannot("read the focus of \(element.type.name)") }
        return stateui_winui_focused(view.handle)
    }

    func reaches(_ element: MountedElement, at point: Point) throws -> Bool {
        guard let native = element.native as? WinUIElement, let view = native.view else {
            throw DriverCannot("read what reaches \(element.type.name)")
        }
        if let runtime { didLayOut(runtime.layOut()) }
        try checkLayout()
        // The point is of the element's laid-out rectangle, no transform in it.
        let corner = native.windowCorner ?? view.origin
        return stateui_winui_reaches(view.handle, corner.x + point.x, corner.y + point.y)
    }

    /// The acrylic the inset's layer stands on, shown.
    func showsEdge(under view: MountedElement) throws -> Bool {
        guard let layer = (view.parent?.native as? WinUIElement)?.view as? WinUIZStackView else {
            throw DriverCannot("read the edge under an inset")
        }
        return layer.insetGround.map { stateui_winui_is_shown($0.acrylic.handle) } ?? false
    }

    /// The layout's children by where each one's view is drawn in its panel: by `Canvas.ZIndex`, then its place
    /// among the panel's children - the last drawn last.
    func drawingOrder(of layout: MountedElement) throws -> [MountedElement] {
        let cannot = DriverCannot("read the drawing order of \(layout.type.name)")
        guard let view = (layout.native as? WinUIElement)?.view else { throw cannot }
        let panel = (view as? WinUISplitView)?.panes ?? view
        return try layout.presentedChildren.map { child in
            guard let view = (child.native as? WinUIElement)?.view, let drawn = panel.drawnPlace(of: view) else {
                throw cannot
            }
            return (child, drawn.depth, drawn.place)
        }
        .sorted { ($0.1, $0.2) < ($1.1, $1.2) }.map(\.0)
    }

    func question(over element: MountedElement) throws -> ShownQuestion? {
        for content in contents(asked: element) {
            guard let asked = asked(over: content.handle) else { continue }
            return ShownQuestion(
                title: asked.title, message: asked.message,
                buttons: ([asked.accept, asked.cancel] + asked.choices).filter { !$0.isEmpty },
                field: asked.field)
        }
        return nil
    }

    /// The contents a question over `element` may stand on: its window's, or every window's for an element standing
    /// in none - the application.
    func contents(asked element: MountedElement) -> [WinUIView] {
        if let own = try? window(of: element) { return own.content.map { [$0] } ?? [] }
        return runtime?.windows.compactMap { $0.window.content } ?? []
    }

    /// The theme the user's window shows in now.
    func theme() throws -> Theme {
        guard let window = runtime?.userWindow else { throw DriverCannot("read the theme: no window shows") }
        return Theme(rawValue: stateui_winui_window_actual_theme(window.handle)) ?? .light
    }

    func announced() throws -> [String] {
        runtime?.actToolkit.announcedForTesting ?? []
    }

    /// What the share sheet the host holds offers: its words, then its address on a line of its own.
    func shared(over element: MountedElement) throws -> String? {
        runtime?.actToolkit.sharing?.shared.together
    }

    func fileDialog(over element: MountedElement) throws -> ShownFileDialog? {
        switch stateui_winui_file_dialog() {
        case 0: .open
        case 1: .save
        default: nil
        }
    }

    func launched() throws -> [String] {
        // An address as written; a file - a path, no scheme - by its name.
        (runtime?.fileToolkit.launchedForTesting ?? []).map { target in
            target.contains("://") ? target : String(target.split { $0 == "\\" || $0 == "/" }.last ?? Substring(target))
        }
    }

    func color(of element: MountedElement, at point: Point) throws -> Color? {
        try colors(of: element, at: [point])[0]
    }

    /// Every point of a sample read from one rendering of its room, however many the points.
    func colors(of element: MountedElement, at points: [Point]) throws -> [Color?] {
        guard let view = (element.native as? WinUIElement)?.view else { throw DriverCannot("read the color of \(element.type.name)") }
        // A shape or a picture renders only what it draws, from the first thing drawn; a layout renders whole from
        // its corner, so a point of any other view is read in the layout placing it, where StateUI placed the view.
        if let runtime { didLayOut(runtime.layOut()) }
        try checkLayout()
        let size = view.laidOutFrame
        let frame = DrawingFrame(width: size.width, height: size.height)
        guard frame.covers(points, of: element.type) else { throw DriverCannot("obtain a complete drawing of \(element.type.name)") }
        let placing = view is WinUILayoutView ? nil : view.placingLayout
        let room = placing ?? view
        let places = points.map { point in
            placing.map { _ in (point.x + view.placedFrame.x, point.y + view.placedFrame.y) } ?? (point.x, point.y)
        }
        return room.pixels(at: places).map { argb in argb >> 24 > 0x80 ? Self.color(argb | 0xFF00_0000) : nil }
    }

    func logged() throws -> [String] {
        written.lines
    }

    var liveViews: Int? {
        WinUIView.liveCount
    }

    func kept(_ key: String, inScene: Bool) throws -> String? {
        if inScene { return WinUIKeptValues.readScenes().scenes.first?.values[key]?.string }
        return WinUIKeptValues.read().words[key]
    }

    /// The question showing over the window whose content is `content`, as WinUI's dialog holds it; nil for none.
    func asked(over content: StateUIObjectRef) -> WinUIAsked? {
        let length = stateui_winui_question(content, nil, 0)
        guard length >= 0 else { return nil }
        var bytes = [CChar](repeating: 0, count: Int(length) + 1)
        _ = stateui_winui_question(content, &bytes, Int32(bytes.count))
        let parts = String(decoding: bytes.prefix(Int(length)).map { UInt8(bitPattern: $0) }, as: UTF8.self)
            .split(separator: "\u{1F}", omittingEmptySubsequences: false).map(String.init)
        guard parts.count >= 5 else { return nil }
        return WinUIAsked(
            title: parts[0], message: parts[1], accept: parts[2], cancel: parts[3],
            field: parts[4] == "\u{01}" ? nil : parts[4], choices: Array(parts.dropFirst(5)))
    }

    /// The view whose menu holds a menu's item or a submenu - a view's context menu, or the window's bar - and its
    /// place among that menu's items, as WinUI chooses them.
    func menuPlace(of element: MountedElement) -> (owner: WinUIView, index: Int)? {
        var menu = element
        while let parent = menu.parent, ![.contextMenu, .buttonMenu, .page].contains(parent.type) { menu = parent }
        guard let top = menu.parent else { return nil }
        let index = Self.flat(top).prefix { $0 !== element }.map(Self.items(of:)).reduce(0, +)
        if top.type == .contextMenu || top.type == .buttonMenu, let owner = (top.parent?.native as? WinUIElement)?.view {
            // A button's context menu's items stand after its own menu's.
            let own = top.type == .contextMenu ? top.parent?.children.first { $0.type == .buttonMenu } : nil
            return (owner, index + (own.map { Self.flat($0).map(Self.items(of:)).reduce(0, +) } ?? 0))
        }
        guard let bar = runtime?.window?.menuBar else { return nil }
        return (bar, index)
    }

    /// The bar's button whose menu holds a menu's item, and the item's place among that menu's items.
    func barMenuPlace(of element: MountedElement) -> (button: MountedElement, index: Int)? {
        var menu = element
        while let parent = menu.parent, parent.type != .buttonMenu {
            guard parent.type == .menu else { return nil }
            menu = parent
        }
        guard let slot = menu.parent, let button = slot.parent, button.type == .toolbarButton else { return nil }
        let items = Self.flat(slot).filter { Self.menuEntries.contains($0.type) }
        return items.firstIndex { $0 === element }.map { (button, $0) }
    }

    /// The bar's button whose menu holds a picker's group, and the place of the group's first row among that menu's
    /// items - a picker's rows each an item.
    func barMenuRow(of element: MountedElement) -> (button: MountedElement, index: Int)? {
        var menu = element
        while let parent = menu.parent, parent.type != .buttonMenu {
            guard parent.type == .menu else { return nil }
            menu = parent
        }
        guard let slot = menu.parent, let button = slot.parent, button.type == .toolbarButton else { return nil }
        return (button, Self.flat(slot).prefix { $0 !== element }.map(Self.items(of:)).reduce(0, +))
    }

    /// How many items the relay's menu of the bar's button `button` holds before its own menu's: behind "more", its own
    /// action first where its click is its own (`ButtonMenu.inOverflow`).
    static func itemsBefore(_ button: MountedElement, behindMore: Bool) -> Int {
        behindMore && ButtonMenu.opening(of: button) != .click ? 1 : 0
    }

    /// `element` and everything under it, in the order a menu lists them.
    static func flat(_ element: MountedElement) -> [MountedElement] {
        element.children.flatMap { [$0] + flat($0) }
    }

    /// The place of `element` among the entries of its kind in its menu, in order.
    static func place(of element: MountedElement, among kind: NodeType) -> Int {
        var top = element
        while let parent = top.parent, ![.contextMenu, .buttonMenu, .page].contains(parent.type) { top = parent }
        let alike: Set<NodeType> = menuEntries.contains(kind) ? menuEntries : [kind]
        return flat(top.parent ?? top).filter { alike.contains($0.type) }.firstIndex { $0 === element } ?? 0
    }

    /// The kinds of a menu's entries WinUI lists as its items: an action's and a setting's.
    static let menuEntries: Set<NodeType> = [.menuItem, .menuToggle]

    /// How many of its menu's items WinUI lists for `element`: an action and a setting one each, a picker one for each
    /// of its rows.
    static func items(of element: MountedElement) -> Int {
        if element.type == .menuPicker { return element.value(.options)?.strings?.count ?? 0 }
        return menuEntries.contains(element.type) ? 1 : 0
    }

    /// The view whose menu holds `picker`'s group, and its rows' places among that menu's items, in order.
    func rowPlaces(of picker: MountedElement) throws -> (owner: WinUIView, places: Range<Int>) {
        guard let (owner, first) = menuPlace(of: picker) else { throw DriverCannot("find \(picker.type.name) in its menu") }
        return (owner, first..<(first + Self.items(of: picker)))
    }

    /// The row at `index` of `picker`'s group, held by its item: choosing it invokes that item, as assistive
    /// technology does, whatever the menu has become.
    func heldRow(_ index: Int, of picker: MountedElement) throws -> HeldRow {
        let (owner, places) = try rowPlaces(of: picker)
        guard places.indices.contains(places.lowerBound + index),
              let item = stateui_winui_menus_item(owner.handle, Int32(places.lowerBound + index))
        else { throw DriverCannot(.choose(index), on: picker) }
        let held = WinUIHeldItem(item)
        return HeldRow { stateui_winui_menus_choose_item(held.item) }
    }

    /// A menu's entries as WinUI's reader writes them - "Copy;-;!Paste;Share[Mail]" - each by its caption, whether
    /// it can be chosen and whether it opens a submenu; separators left out.
    static func entries(of menu: String) -> [(caption: String, enabled: Bool, submenu: Bool)] {
        var entries: [(caption: String, enabled: Bool, submenu: Bool)] = []
        var word = ""
        func close(submenu: Bool) {
            guard !word.isEmpty, word != "-" else { word = ""; return }
            let enabled = !word.hasPrefix("!")
            entries.append((String(word.drop { $0 == "!" }), enabled, submenu))
            word = ""
        }
        for letter in menu {
            switch letter {
            case "[": close(submenu: true)
            case ";", "]": close(submenu: false)
            default: word.append(letter)
            }
        }
        close(submenu: false)
        return entries
    }
}

/// A question as WinUI's dialog holds it: its words, its buttons' captions and its field's words.
struct WinUIAsked {
    let title: String
    let message: String
    let accept: String
    let cancel: String
    let field: String?
    let choices: [String]
}

/// What the WinUI host wrote to its log while a driver listened, each line also printed.
final class WinUILogLines: @unchecked Sendable {
    private(set) var lines: [String] = []

    /// Listens to the host's log from now on.
    @MainActor func listen() {
        lines = []
        WinUIRuntime.log = HostLog(host: "WinUI") { [self] line in
            lines.append(line)
            print(line, terminator: "")
        }
    }
}
