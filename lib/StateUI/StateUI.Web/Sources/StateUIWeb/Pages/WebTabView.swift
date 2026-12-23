// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A TabView: a strip of its tabs - each its picture beside its name - over its pages, which stand in one cell, the
/// selected one shown - the others kept as they stood.
/// Design: docs/design/platforms/web/pages.md#tabs
@MainActor
final class WebTabView: WebDOMView {
    /// Which tab the view shows, by the host layer's rule.
    private(set) var selection = TabSelection()

    /// The user selected a tab: the one shown before, and the one selected.
    var onSelection: ((_ previous: Int, _ selected: Int) -> Void)?

    let strip = WebDOMView(tag: "div")
    let pages = WebLayoutView(arrangement: .layers)
    private var tabs: [WebDOMView] = []
    private var names: [WebDOMView] = []
    private var faces: [WebChoiceFace] = []

    init() {
        super.init(tag: "section")
        attribute("class", "stateui-tabs")
        strip.attribute("class", "stateui-tab-strip")
        strip.attribute("role", "tablist")
        pages.attribute("class", "stateui-tab-pages")
        WebRelay.insert(strip.node, into: node, at: 0)
        WebRelay.insert(pages.node, into: node, at: 1)
    }

    /// Paints the strip as the bars on its path are painted - their color or gradient, their words' (a tab under
    /// the pointer in the page's), and no blur under a clear one - so it stands as one with the window's bar; the
    /// bar's own look where nothing is said.
    /// Design: docs/design/platforms/web/pages.md#tabs
    func showColors(background: MemberValue?, foreground: MemberValue?) {
        strip.styleBackground("--stateui-bar-background", background.map { WebBox(fill: $0) })
        strip.style("--stateui-bar-filter", HostBrush(background).isClear ? "none" : nil)
        strip.style("--stateui-bar-foreground", WebCSS.color(BandTextColor.color(on: background, written: foreground)))
    }

    /// The tabs' pages, in order.
    func setTabs(_ views: [WebDOMView]) {
        pages.setItems(views.map { ($0, { LayoutValues() }) })
        tabs = views
        showSelected()
    }

    /// Shows `shown` on the strip, each tab's name and picture, and the one the tree asks for among `elements` where the
    /// user has not selected another since; answers the tab shown instead of one the tree named that went, to tell it.
    @discardableResult
    func show(_ shown: [ShownChoice], requested: Int?, among elements: [ElementID]) -> Int? {
        while names.count < shown.count { names.append(name(at: names.count)) }
        while names.count > shown.count {
            faces.removeLast().release()
            names.removeLast().release()
        }
        for (index, tab) in shown.enumerated() {
            faces[index].show(tab)
            WebRelay.insert(names[index].node, into: strip.node, at: index)
        }
        let asked = selection.ask(requested, among: elements)
        showSelected()
        return asked.tell
    }

    /// A button naming the tab at `index` - its picture, then its words - which selects it.
    private func name(at index: Int) -> WebDOMView {
        let button = WebDOMView(tag: "button")
        button.attribute("type", "button")
        button.attribute("role", "tab")
        button.attribute("class", "stateui-tab")
        faces.append(WebChoiceFace(on: button))
        button.listen("click") { [weak self] in self?.userSelected(index) }
        return button
    }

    /// Selects a tab as the user's strip does.
    func userSelected(_ index: Int) {
        guard let previous = selection.select(index, of: tabs.count) else { return }
        showSelected()
        onSelection?(previous, index)
    }

    private func showSelected() {
        let shown = selection.shown(among: tabs.count)
        for (index, tab) in tabs.enumerated() { tab.attribute("data-covered", index == shown ? nil : "") }
        // The keyboard comes to the selected tab alone; the arrows go on from it to the others.
        for (index, name) in names.enumerated() {
            name.attribute("aria-selected", index == shown ? "true" : "false")
            name.attribute("tabindex", index == shown ? "0" : "-1")
        }
    }

    override func release() {
        for face in faces { face.release() }
        for name in names { name.release() }
        strip.release()
        pages.release()
        onSelection = nil
        super.release()
    }
}
