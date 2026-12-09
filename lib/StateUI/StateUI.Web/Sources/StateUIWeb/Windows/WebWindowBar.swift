// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The window's one bar, over the page the user sees: the sidebar's toggle, the way back, the title area the
/// sidebar's page names the application with, the page's title - or the view the page declares in its place - the
/// actions it declares and a menu of those behind it and of its menus - the host layer's
/// `WindowChrome`. Beside a sidebar shown, the bar stands in two parts: over the sidebar the name, the sidebar's part's
/// actions and the toggle, the rest over the detail.
/// Design: docs/design/platforms/web/pages.md#the-windows-bar
@MainActor
final class WebWindowBar: WebDOMView {
    private let toggle = WebDOMView(tag: "button")
    private let back = WebDOMView(tag: "button")
    private let brand = WebDOMView(tag: "div")
    private let mark = WebImageView()
    private let heading = WebDOMView(tag: "div")
    private let name = WebDOMView(tag: "span")
    private let title = WebDOMView(tag: "span")
    private let words = WebDOMView(tag: "span")
    private let lead = WebDOMView(tag: "div")
    private let side = WebDOMView(tag: "div")
    private let start = WebDOMView(tag: "div")
    private let leading = WebDOMView(tag: "div")
    private let trailing = WebDOMView(tag: "div")
    private let sideLeading = WebDOMView(tag: "div")
    private let sideTrailing = WebDOMView(tag: "div")

    /// The view standing in place of the title; nil while the title stands there.
    private weak var titleView: WebDOMView?

    /// The page's search at the bar's end: the slot holding its field, the button it folds into, the field, and how
    /// it stands (`BarSearchFold`).
    private let searchSlot = WebDOMView(tag: "div")
    private let searchButton = WebDOMView(tag: "button")
    private weak var searchField: WebDOMView?
    private var searchFold = BarSearchFold()

    /// The button of each action shown, by the item it stands for.
    private(set) var buttons: [ObjectIdentifier: WebBarButton] = [:]

    /// The groups of actions shown over the detail, each a run of buttons standing together, and over the sidebar.
    private var groups: [WebBarGroup] = []
    private var sideGroups: [WebBarGroup] = []

    /// Every group of actions standing on the bar, over the sidebar first.
    var shownGroups: [WebBarGroup] { sideGroups + groups }

    /// The shape drawn on each button of the bar's own, let go of with the bar.
    private var glyphs: [WebDOMView] = []

    /// What the toggle and the way back do.
    var onToggle: () -> Void = {}
    var onBack: () -> Void = {}

    /// What the button closing a sheet does; nil for a window's bar, which has none.
    var onClose: (() -> Void)? {
        didSet { closer.setShown(onClose != nil) }
    }
    private let closer = WebDOMView(tag: "button")

    /// The button opening the actions that stand behind the bar - its overflow - and the menus the page's path
    /// declares; shown where there are any.
    private let more = WebDOMView(tag: "button")
    private var behind: [MenuEntry] = []

    /// The button opening the actions behind the sidebar's part, shown where there are any.
    private let sideMore = WebDOMView(tag: "button")
    private var sideBehind: [MenuEntry] = []

    /// The items of each group shown, in reading order as `groups` stands; the groups placed behind the bar; and
    /// the menus the page's path declares - what More offers besides the groups that leave the bar.
    private var runs: [[MountedElement]] = []
    private var placed: [[MountedElement]] = []
    private var menus: [MenuEntry] = []

    /// The items of each group over the sidebar, in reading order as `sideGroups` stands, and the groups placed
    /// behind the sidebar's part's More.
    private var sideRuns: [[MountedElement]] = []
    private var sidePlaced: [[MountedElement]] = []

    /// The items standing over the sidebar, by identity: one moving to the other part slides there.
    private var sideItems: Set<ObjectIdentifier> = []

    /// What the user is doing to each of the bar's own buttons - a press, the pointer over it - by the button.
    private var ownStates: [ObjectIdentifier: (pressed: Bool, over: Bool)] = [:]

    /// The page under the bar and, over a sidebar, the sidebar's page; the scroller of each listened to, and the
    /// listener the bar hears it by, let go of as another scroller stands there; and whether each part shows its edge.
    private weak var pageUnder: MountedElement?
    private weak var sideUnder: MountedElement?
    private weak var pageRows: WebDOMView?
    private weak var sideRows: WebDOMView?
    private var scrolled: (page: Int32?, side: Int32?) = (nil, nil)
    private var edges = (page: false, side: false)

    init() {
        super.init(tag: "header")
        attribute("class", "stateui-bar")
        attribute("role", "toolbar")
        for (part, kind) in [(brand, "brand"), (heading, "heading"), (name, "name"),
                             (title, "title"), (words, "words"), (lead, "lead"), (side, "side"),
                             (start, "start"), (leading, "actions"), (trailing, "actions"), (sideLeading, "actions"),
                             (sideTrailing, "actions")] {
            part.attribute("class", "stateui-bar-\(kind)")
        }
        sideLeading.attribute("data-edge", "start")
        let said = CoreLink().chromeWords
        glyph(toggle, "sidebar", label: said.sidebar)
        glyph(back, "back", label: said.back)
        glyph(closer, "close", label: said.close)
        glyph(more, "more", label: said.more)
        glyph(sideMore, "more", label: said.more)
        glyph(searchButton, "search", label: said.search)
        searchSlot.attribute("class", "stateui-bar-search")
        searchButton.listen("click") { [weak self] in self?.openSearch() }
        for button in [more, sideMore] { button.attribute("aria-haspopup", "menu") }
        more.listen("click") { [weak self] in
            guard let self else { return }
            WebMenu(behind).show(under: more)
        }
        sideMore.listen("click") { [weak self] in
            guard let self else { return }
            WebMenu(sideBehind).show(under: sideMore)
        }
        closer.setShown(false)
        for button in [toggle, back, closer, more, sideMore, searchButton] { followUser(button) }
        toggle.listen("click") { [weak self] in self?.onToggle() }
        back.listen("click") { [weak self] in self?.onBack() }
        closer.listen("click") { [weak self] in self?.onClose?() }
        for (index, part) in [lead, title, trailing].enumerated() { WebRelay.insert(part.node, into: node, at: index) }
        for (index, part) in [side, start].enumerated() { WebRelay.insert(part.node, into: lead.node, at: index) }
        for (index, part) in [brand, sideLeading, sideTrailing, toggle].enumerated() {
            WebRelay.insert(part.node, into: side.node, at: index)
        }
        for (index, part) in [back, leading].enumerated() { WebRelay.insert(part.node, into: start.node, at: index) }
        WebRelay.insert(mark.node, into: brand.node, at: 0)
        WebRelay.insert(heading.node, into: brand.node, at: 1)
        mark.attribute("data-part", "mark")
        mark.attribute("alt", "")
        WebRelay.insert(name.node, into: heading.node, at: 0)
        WebRelay.insert(words.node, into: title.node, at: 0)
        // The window's width, and the part before the title as a sidebar view's sidebar comes and goes, change what
        // fits.
        followSize { [weak self] in self?.fit() }
        start.followSize { [weak self] in self?.fit() }
        side.followSize { [weak self] in self?.fit() }
    }

    /// The look of the bar's buttons `style` asks for, as the bar's `data-bar-button-style` says it; nil for glass.
    static func look(of style: BarButtonStyle) -> String? {
        switch style {
        case .glass: nil
        case .automatic, .plain: "plain"
        case .rounded: "rounded"
        }
    }

    /// Shows `chrome`: its parts where it has them, its actions in their groups, its colors; `sidebar` says whether
    /// the sidebar view the toggle serves shows its sidebar, nil where there is none.
    func show(_ chrome: WindowChrome, title shown: String, sidebar: Bool?, split: WebSidebarView? = nil) {
        attribute("data-sidebar", sidebar.map { $0 ? "shown" : "hidden" })
        // Its parts move as the sidebar does, and stand at once where it does.
        attribute("data-moves", split?.moves == true ? "" : nil)
        // The part over a sidebar beside the page stands on the sidebar's own ground, as one column with it.
        for name in ["--stateui-sidebar-ground", "--stateui-sidebar-filter"] { style(name, split?.styled(name)) }
        toggle.setShown(chrome.showsSidebarToggle)
        back.setShown(chrome.back != nil)
        back.attribute("title", chrome.back?.title)

        let area = chrome.titleArea
        brand.setShown(area != nil)
        // The application's mark, the sidebar's page's picture, before its name.
        mark.apply(picture: area?.icon, aspect: .fit)
        mark.setShown(area?.icon != nil)
        WebRelay.setText(name.node, area?.title ?? "")
        // A page showing no title leaves its place empty; the tab keeps its name.
        attribute("data-title", chrome.showsTitle ? nil : "none")
        let view = (chrome.center?.native as? WebElement)?.view
        showTitle(chrome.showsTitle ? shown : "", or: view, repeating: area?.title)

        // The bar's material: a color, a gradient over the bar's size, or a blur - a backdrop filter under its
        // color - glass drawn as its blur.
        let material = chrome.material
        let box = WebBox(fill: material.paint, material: material.blur == nil ? nil : material)
        let styles = Dictionary(box.styles(size: .zero), uniquingKeysWith: { first, _ in first })
        styleBackground("--stateui-bar-background", material.isEmpty ? nil : box)
        // A clear bar paints nothing, and only softens what scrolls under it toward the top.
        let clear = HostBrush(chrome.background).isClear
        style("--stateui-bar-filter", clear ? "none" : styles["backdrop-filter"] ?? nil)
        attribute("data-clear", clear ? "" : nil)
        // How what scrolls under the bar shows at its edge: a line along its foot where it is hard, nothing for none.
        attribute("data-edge", chrome.barScrollEdge == .none ? "none" : chrome.barScrollEdge == .hard ? "hard" : nil)
        // Words the tree gives no color stand light on a dark band and dark on a light one.
        style("--stateui-bar-foreground",
            WebCSS.color(BandTextColor.color(on: chrome.background, written: chrome.foreground)))
        // The buttons on glass unless said otherwise: the Web's own look for them, `.automatic`, is plain.
        attribute("data-bar-button-style", Self.look(of: chrome.barButtonStyle))
        style("--stateui-bar-spacing", WebCSS.pixels(chrome.barGroupSpacing))
        for button in [toggle, back, closer, more, sideMore, searchButton] { showOwnLook(button) }

        // An item keeps its button wherever it stands, moving from one part to the other - from where it stood.
        let stood = buttons.mapValues { WebRelay.box(of: $0.node) }
        var kept: [ObjectIdentifier: WebBarButton] = [:]
        var pool = sideGroups + groups
        let sidebar = chrome.sidebarActions
        sideGroups = place(BarPart.groups(of: sidebar.start, leavingRoomOn: "The page's bar"), on: sideLeading, from: &pool, keeping: &kept)
            + place(BarPart.groups(of: sidebar.end, leavingRoomOn: "The page's bar"), on: sideTrailing, from: &pool, keeping: &kept)
        let ending = BarPart.groups(of: chrome.actions.end, leavingRoomOn: "The page's bar")
        groups = place(BarPart.groups(of: chrome.actions.start, leavingRoomOn: "The page's bar"), on: leading, from: &pool, keeping: &kept)
            + place(ending, on: trailing, from: &pool, keeping: &kept)
        for (key, button) in buttons where kept[key] == nil { button.release() }
        for gone in pool { gone.release() }
        buttons = kept
        let overSidebar = Set((BarPart.groups(of: sidebar.start, leavingRoomOn: "The page's bar") + BarPart.groups(of: sidebar.end, leavingRoomOn: "The page's bar")).joined().map(ObjectIdentifier.init))
        for (key, button) in kept where sideItems.contains(key) != overSidebar.contains(key) {
            let box = WebRelay.box(of: button.node)
            guard let was = stood[key], was.width > 0, box.width > 0 else { continue }
            WebRelay.slide(button.node, from: was.x - box.x, was.y - box.y)
        }
        sideItems = overSidebar
        sideRuns = BarPart.groups(of: sidebar.start, leavingRoomOn: "The page's bar") + BarPart.groups(of: sidebar.end, leavingRoomOn: "The page's bar")
        sidePlaced = sidebar.overflowSections
        // With actions of its own, the part over the sidebar stands its name beside them rather than over them.
        attribute("data-side-acts", sideRuns.isEmpty && sidePlaced.isEmpty ? nil : "")
        WebRelay.insert(sideMore.node, into: sideTrailing.node, at: BarPart.groups(of: sidebar.end, leavingRoomOn: "The page's bar").count)
        // The bar ends with the actions behind it, then - a sheet's - the button closing it.
        runs = BarPart.groups(of: chrome.actions.start, leavingRoomOn: "The page's bar") + ending
        placed = chrome.actions.overflowSections
        // A page keeps no Edit menu of its own: one the page joins holds the field's undoing, clipboard and selection.
        menus = chrome.menus
            .editing(CoreLink().editWords, redo: KeyboardShortcut("z", modifiers: [.primary, .shift])).menus
        showSearch((chrome.search?.native as? WebElement)?.view)
        WebRelay.insert(searchSlot.node, into: trailing.node, at: ending.count)
        WebRelay.insert(searchButton.node, into: trailing.node, at: ending.count + 1)
        WebRelay.insert(more.node, into: trailing.node, at: ending.count + 2)
        WebRelay.insert(closer.node, into: trailing.node, at: ending.count + 3)
        fit()
    }

    /// Follows what of `page` stands under the bar, and of `sidebar` under its part over a sidebar, and shows each
    /// part's edge while anything does (`ToolbarEdge.covers`): `data-under` over the page, `data-side-under` over the
    /// sidebar.
    /// Design: docs/design/host/layout.md#a-bar-at-the-top
    func follow(page: MountedElement?, sidebar: MountedElement?) {
        (pageUnder, sideUnder) = (page, sidebar)
        showEdges()
    }

    /// Each part's edge, read again from its page as its rows move.
    private func showEdges() {
        let page = covers(pageUnder, listened: &pageRows, by: &scrolled.page)
        let side = covers(sideUnder, listened: &sideRows, by: &scrolled.side)
        if page != edges.page { attribute("data-under", page ? "" : nil) }
        if side != edges.side { attribute("data-side-under", side ? "" : nil) }
        edges = (page, side)
    }

    /// Whether anything of `page` stands under its part of the bar, its scroller listened to by one `listener`.
    private func covers(_ page: MountedElement?, listened: inout WebDOMView?, by listener: inout Int32?) -> Bool {
        let rows = page?.pageScroller?.web.view
        if rows !== listened {
            if let listener { WebRelay.forget(listener) }
            listener = rows.map { rows in
                let heard = WebRelay.listener { [weak self] in self?.showEdges() }
                WebRelay.listen(rows.node, "scroll", heard)
                return heard
            }
            listened = rows
        }
        guard let page else { return false }
        let runs = SafeAreaArithmetic.under(page.contentIgnoresSafeArea, direction: page.layoutDirection).top
        let scroller = rows.map { (offset: WebElement.standing($0), reach: WebElement.reach($0)) }
        return ToolbarEdge.top.covers(contentRunsUnder: runs, scroller: scroller)
    }

    /// Stands `runs` on `edge`, each a group of buttons - a group of `pool` taken before one is made, an item's
    /// button the one standing for it - each item's button joining `kept`; the groups standing.
    private func place(
        _ runs: [[MountedElement]], on edge: WebDOMView, from pool: inout [WebBarGroup],
        keeping kept: inout [ObjectIdentifier: WebBarButton]
    ) -> [WebBarGroup] {
        runs.enumerated().map { place, items in
            let group = pool.isEmpty ? WebBarGroup() : pool.removeFirst()
            group.show(items.first?.parent)
            WebRelay.insert(group.node, into: edge.node, at: place)
            for (index, item) in items.enumerated() {
                // A button opens its item's menu one way for good: an item opening it another way is another.
                let button = WebBarButton.standing(for: item, from: &buttons)
                button.show(item)
                WebRelay.insert(button.node, into: group.node, at: index)
                kept[ObjectIdentifier(item)] = button
            }
            return group
        }
    }

    /// Stands as many groups on the bar as fit beside its title - the first in reading order - and the rest behind
    /// More (`BarFit`); a title left less room than a few letters stands hidden, as an ellipsis alone says nothing.
    /// Design: docs/design/platforms/web/pages.md#a-bar-with-no-room
    private func fit() {
        // The part over the sidebar first: what it holds past its edges would crowd the detail's.
        let sideStanding = BarFit.standing(groups: sideGroups.count) { trial in
            standSide(trial.groups)
            return !WebRelay.crowded(side.node)
        }
        standSide(sideStanding.groups)
        title.attribute("data-squeezed", nil)
        let standing: BarFit.Standing
        if searchField == nil {
            standSearch(nil)
            standing = BarFit.standing(groups: groups.count) { trial in
                stand(trial)
                return !WebRelay.crowded(node)
            }
        } else {
            let holding = searchField.map { !WebRelay.value(of: $0.node).isEmpty } ?? false
            // How it stands folded while the bar tries a standing: opened where it was, or holds words.
            let folded: BarSearchFold.Standing = searchFold.isOpened || holding ? .opened : .folded
            let found = searchFold.standing(groups: groups.count, holdingWords: holding) { trial, asField in
                standSearch(asField ? .field : folded)
                stand(trial)
                return !WebRelay.crowded(node)
            }
            standSearch(found.search)
            standing = found.bar
        }
        stand(standing)
        let squeezed = standing.title == .between && WebRelay.size(of: title.node).width < Self.leastTitle
        title.attribute("data-squeezed", squeezed ? "" : nil)
    }

    /// The groups `standing` keeps on the bar shown, the others' items behind More, and the title as it stands.
    private func stand(_ standing: BarFit.Standing) {
        for (index, group) in groups.enumerated() { group.setShown(index < standing.groups) }
        attribute("data-crowded", standing.title == .between ? "" : nil)
        behind = BarFit.behind(left: Array(runs.dropFirst(standing.groups)), placed: placed)
        if !behind.isEmpty, !menus.isEmpty { behind.append(.separator) }
        behind += menus
        more.setShown(!behind.isEmpty)
    }

    /// The first `count` groups over the sidebar shown, the others' items behind the sidebar's part's More.
    private func standSide(_ count: Int) {
        for (index, group) in sideGroups.enumerated() { group.setShown(index < count) }
        sideBehind = BarFit.behind(left: Array(sideRuns.dropFirst(count)), placed: sidePlaced)
        sideMore.setShown(!sideBehind.isEmpty)
    }

    /// Holds `field` as the page's search, or none.
    private func showSearch(_ field: WebDOMView?) {
        guard field !== searchField else { return }
        if let searchField, !searchField.isReleased { WebRelay.detach(searchField.node) }
        searchField = field
        searchFold = BarSearchFold()
        guard let field else { return }
        WebRelay.insert(field.node, into: searchSlot.node, at: 0)
        // Opened from its button, it folds again as it lets the keyboard go holding no words.
        field.listen("focusout") { [weak self, weak field] in
            guard let self, let field, !field.isReleased else { return }
            searchFold.letKeyboardGo(holding: WebRelay.value(of: field.node))
            fit()
        }
    }

    /// The search standing as `standing` says - a field, its button, or its field opened across the bar's end - or
    /// neither for nil.
    private func standSearch(_ standing: BarSearchFold.Standing?) {
        searchSlot.setShown(standing == .field || standing == .opened)
        searchButton.setShown(standing == .folded)
        attribute("data-search", standing == .opened ? "opened" : nil)
    }

    /// The user pressed the folded search's button: its field opens, holding the keyboard.
    private func openSearch() {
        searchFold.open()
        fit()
        if let searchField { _ = WebRelay.focus(searchField.node) }
    }

    /// The least room a title stands in: a few letters and an ellipsis, which say what the page is.
    private static let leastTitle = 72.0

    /// The title's words, or `view` in their place where the page declares one.
    private func showTitle(_ shown: String, or view: WebDOMView?, repeating name: String?) {
        if let titleView, titleView !== view, !titleView.isReleased { WebRelay.detach(titleView.node) }
        titleView = view
        if let view { WebRelay.insert(view.node, into: title.node, at: 0) }
        WebRelay.setText(words.node, view == nil ? shown : "")
        words.setShown(view == nil)
        title.setShown(view != nil || !shown.isEmpty)
        title.attribute("data-repeats", view == nil && shown == name ? "" : nil)
        title.attribute("data-holds-view", view == nil ? nil : "")
    }

    /// Follows what the user does to one of the bar's own buttons - the pointer over it, a press - and shows it
    /// in the look the application's style for every toolbar button gives that state (`BarOwnButtons`). A finger
    /// hovers over nothing.
    /// Design: docs/design/platforms/web/pages.md#a-bars-items-in-the-applications-look
    private func followUser(_ button: WebDOMView) {
        let key = ObjectIdentifier(button)
        let moves: [(String, (inout (pressed: Bool, over: Bool)) -> Void)] = [
            ("pointerenter", { $0.over = true }), ("pointerleave", { $0 = (false, false) }),
            ("pointerdown", { $0.pressed = true }), ("pointerup", { $0.pressed = false }),
            ("pointercancel", { $0.pressed = false }),
        ]
        for (said, move) in moves {
            button.listen(said) { [weak self, weak button] in
                guard let self, let button, said != "pointerenter" || WebRelay.eventPointer.kind != .touch else { return }
                move(&ownStates[key, default: (false, false)])
                showOwnLook(button)
            }
        }
    }

    /// One of the bar's own buttons in the look its user's state gives it.
    private func showOwnLook(_ button: WebDOMView) {
        let state = ownStates[ObjectIdentifier(button)] ?? (false, false)
        let look = BarOwnButtons.look(pressed: state.pressed, hovered: state.over, edge: .top)
        button.showBarLook { look[$0] }
    }

    private func glyph(_ button: WebDOMView, _ glyph: String, label: String) {
        button.attribute("type", "button")
        button.attribute("aria-label", label)
        button.attribute("title", label)
        let shape = WebDOMView(tag: "span")
        shape.attribute("class", "stateui-glyph")
        shape.attribute("data-glyph", glyph)
        WebRelay.insert(shape.node, into: button.node, at: 0)
        glyphs.append(shape)
    }

    override func release() {
        for listener in [scrolled.page, scrolled.side] { if let listener { WebRelay.forget(listener) } }
        for button in buttons.values { button.release() }
        for group in groups + sideGroups { group.release() }
        for shape in glyphs { shape.release() }
        let parts = [
            toggle, back, closer, more, sideMore, searchButton, searchSlot, name, heading, mark, brand, words, title,
            leading, trailing, sideLeading, sideTrailing, side, start, lead,
        ]
        for part in parts {
            part.release()
        }
        super.release()
    }
}
