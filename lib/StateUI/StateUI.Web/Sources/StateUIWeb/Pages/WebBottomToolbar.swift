// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The bar at a page's foot (`.toolbar(.bottom)`): its leading groups at its start, the rest at
/// its end - the window's bar's groups and buttons - as many as fit, the rest and those placed there behind its More
/// (`BarFit`).
/// Design: docs/design/platforms/web/pages.md#the-bar-at-the-foot
@MainActor
final class WebBottomToolbar: WebDOMView {
    override var role: String? { "toolbar" }

    private let leading = WebDOMView(tag: "div")
    private let trailing = WebDOMView(tag: "div")

    /// The button opening the actions behind the bar, shown where there are any.
    let more = WebDOMView(tag: "button")
    private let own = WebOwnButtons(at: .bottom)
    private let glyph = WebDOMView(tag: "span")
    private var behind: [MenuEntry] = []

    /// The page at whose foot it stands, or the toolbar in content it shows, which a menu of its goes with.
    weak var holder: MountedElement?

    /// The button of each item shown, by the item it stands for.
    private(set) var buttons: [ObjectIdentifier: WebBarButton] = [:]

    /// One part standing at an edge: a group of buttons, or the bar's room.
    private struct Placed {
        let view: WebDOMView
        let edge: WebDOMView
    }

    /// The parts shown at either edge, the start's then the end's, in reading order; the groups and the room among
    /// them; the items of each group in reading order.
    private var parts: [Placed] = []
    private var groups: [WebBarGroup] = []
    private var rooms: [WebBarRoom] = []
    private var runs: [[MountedElement]] = []

    /// The bar's search among its parts.
    private(set) lazy var search = WebBarSearch(on: self, own: own) { [weak self] in self?.fit() }

    /// The groups placed behind the bar.
    private var placed: [[MountedElement]] = []

    /// The bar at a page's foot, or - `standsInContent` - a toolbar standing in content: the same bar, a view its
    /// layout places, on the ground and in the color it is given.
    /// Design: docs/design/platforms/web/pages.md#a-toolbar-standing-in-content
    init(standsInContent: Bool = false) {
        self.standsInContent = standsInContent
        super.init(tag: "div")
        attribute("class", standsInContent ? "stateui-bottom-toolbar stateui-toolbar" : "stateui-bottom-toolbar")
        writeRole()
        for part in [leading, trailing] { part.attribute("class", "stateui-bar-actions") }
        leading.attribute("data-edge", "start")
        let said = CoreLink().chromeWords.more
        more.attribute("type", "button")
        more.attribute("aria-label", said)
        more.attribute("title", said)
        more.attribute("aria-haspopup", "menu")
        glyph.attribute("class", "stateui-glyph")
        glyph.attribute("data-glyph", "more")
        WebRelay.insert(glyph.node, into: more.node, at: 0)
        own.follow(more)
        more.listen("click") { [weak self] in
            guard let self else { return }
            WebMenu(behind).show(under: more, of: holder)
        }
        WebRelay.insert(leading.node, into: node, at: 0)
        WebRelay.insert(trailing.node, into: node, at: 1)
        followSize { [weak self] in self?.fit() }
        standByWhatItHolds()
        // One in content is dressed again only where its look or its room is said.
        if standsInContent { wear(.automatic, groupSpacing: nil) }
    }

    /// Whether it is a toolbar standing in content, whose owner alone says whether it shows.
    private let standsInContent: Bool

    /// A toolbar standing in content draws its view's own background where its bar is given no ground: both are
    /// the one box's, so the bar's ground stands while it is given one, whichever was written last.
    /// Design: docs/design/platforms/web/pages.md#a-toolbar-standing-in-content
    override func setBackground(_ value: MemberValue?) {
        guard standsInContent else { return super.setBackground(value) }
        style("--stateui-view-background", WebCSS.fill(HostMaterial(value).painted))
    }

    /// A page's foot stands or leaves as it holds items or none. A toolbar standing in content writes nothing of
    /// its showing: the host layer's one rule hides it while it holds nothing, and while its owner says so.
    private func standByWhatItHolds() {
        if !standsInContent { setShown(holdsItems) }
    }

    /// Stands its items as `look` says and, where nothing is said, a desktop's bare, in the Web's own look for a bar's
    /// items, a touch screen's on glass; its groups `groupSpacing` apart, the stylesheet's room where nil.
    /// Design: docs/design/platforms/web/pages.md#the-bar-at-the-foot
    func wear(_ look: BarItemLook, groupSpacing: Double?) {
        attribute("data-bar-item-look",
                  look == .automatic ? (WebRelay.touchScreen == 0 ? "plain" : nil) : WebWindowBar.word(for: look))
        style("--stateui-bar-spacing", WebCSS.pixels(groupSpacing))
    }

    /// Wears the ground and the color a toolbar standing in content says: a color, a gradient over its size or a
    /// blur under its color, and the color of what stands on it - the page's where nil.
    func wear(material: HostMaterial, foreground: MemberValue?) {
        let box = WebBox(fill: material.paint, material: material.blur == nil ? nil : material)
        let styles = Dictionary(box.styles(size: .zero), uniquingKeysWith: { first, _ in first })
        styleBackground("--stateui-bar-background", material.isEmpty ? nil : box)
        style("--stateui-bar-filter", material.isEmpty ? nil : styles["backdrop-filter"] ?? nil)
        style("--stateui-bar-foreground", WebCSS.color(foreground))
    }

    /// Whether it holds anything to show.
    var holdsItems: Bool {
        !(runs.isEmpty && placed.isEmpty) || search.field != nil
    }

    /// Shows `actions`, each item keeping its button.
    func show(_ actions: ChromeActions) {
        for button in [more, search.button] { own.show(button) }
        var pool = groups
        var roomPool = rooms
        var kept: [ObjectIdentifier: WebBarButton] = [:]
        search.show((actions.search?.native as? WebElement)?.view, collapses: actions.search?.alwaysCollapses == true)
        if actions.search == nil { WebRelay.detach(search.part.node) }
        runs = BarPart.groups(of: actions.start) + BarPart.groups(of: actions.end)
        WebBarGroup.release(&pool, &buttons, standingForNoneOf: runs)
        let spaces = (actions.start + actions.end).compactMap { if case .space(let room) = $0 { room } else { nil } }
        roomPool.removeAll { view in
            let goes = !spaces.contains { $0 === view.room }
            if goes { view.release() }
            return goes
        }
        let ending = place(actions.end, on: trailing, from: &pool, rooms: &roomPool, keeping: &kept)
        parts = place(actions.start, on: leading, from: &pool, rooms: &roomPool, keeping: &kept) + ending
        groups = parts.compactMap { $0.view as? WebBarGroup }
        rooms = parts.compactMap { $0.view as? WebBarRoom }
        buttons = kept
        placed = actions.overflowSections
        attribute("data-placed-overflow", placed.isEmpty ? nil : "")
        WebRelay.insert(more.node, into: trailing.node, at: ending.count)
        standByWhatItHolds()
        fit()
    }

    /// Stands `parts` on `edge` - a group of buttons, the one of `pool` standing for it, an item's button the one
    /// standing for the item, each item's button joining `kept`; the bar's room, the one of `rooms` standing for it;
    /// the parts standing.
    private func place(
        _ parts: [BarPart], on edge: WebDOMView, from pool: inout [WebBarGroup], rooms: inout [WebBarRoom],
        keeping kept: inout [ObjectIdentifier: WebBarButton]
    ) -> [Placed] {
        parts.enumerated().map { place, part in
            switch part {
            case .search:
                WebRelay.insert(search.part.node, into: edge.node, at: place)
                return Placed(view: search.part, edge: edge)
            case .space(let room):
                let view = rooms.firstIndex { $0.room === room }.map { rooms.remove(at: $0) } ?? WebBarRoom()
                view.show(room)
                WebRelay.insert(view.node, into: edge.node, at: place)
                return Placed(view: view, edge: edge)
            case .group(let items):
                let group = WebBarGroup.standing(for: items, from: &pool)
                WebRelay.insert(group.node, into: edge.node, at: place)
                for (index, item) in items.enumerated() {
                    let button = WebBarButton.standing(for: item, from: &buttons)
                    button.page = holder
                    button.show(item)
                    WebRelay.insert(button.node, into: group.node, at: index)
                    kept[ObjectIdentifier(item)] = button
                }
                return Placed(view: group, edge: edge)
            }
        }
    }

    /// Stands as many groups as fit, the first in reading order, and the rest behind More.
    private func fit() {
        let standing = search.fit(groups: groups.count) { trial in
            stand(trial.groups)
            return !WebRelay.crowded(node)
        }
        stand(standing.groups)
    }

    /// The first `count` groups shown with the room among them, the others' items behind More; an edge holding
    /// flexible room shown takes the bar's free room, for its room to take.
    /// Design: docs/design/host/pages.md#room-on-a-bar
    private func stand(_ count: Int) {
        let kept = BarPart.fitting(parts, groups: count) { $0.view is WebBarGroup }.kept
        // The search shows itself, whatever groups leave.
        for part in parts where part.view !== search.part { part.view.setShown(kept.contains { $0.view === part.view }) }
        let standing = parts.filter { part in part.view === search.part || kept.contains { $0.view === part.view } }
        let free = BarFreeRoom(start: standing.filter { $0.edge === leading }, end: standing.filter { $0.edge === trailing }) {
            $0.view === search.part ? search.standing != .folded : ($0.view as? WebBarRoom)?.flexes == true
        }
        leading.attribute("data-flexes", free.start ? "" : nil)
        trailing.attribute("data-flexes", free.end ? "" : nil)
        behind = BarFit.behind(left: Array(runs.dropFirst(count)), placed: placed)
        more.setShown(!behind.isEmpty)
    }

    /// Whether the item `item` stands behind the bar's More.
    func standsBehindForTesting(_ item: MountedElement) -> Bool {
        behind.contains { $0.element === item }
    }

    override func release() {
        for button in buttons.values { button.release() }
        for group in groups { group.release() }
        for room in rooms { room.release() }
        search.release()
        for part in [glyph, more, leading, trailing] { part.release() }
        super.release()
    }
}
