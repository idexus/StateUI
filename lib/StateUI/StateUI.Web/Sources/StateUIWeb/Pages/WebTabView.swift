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

    /// A tab's name on the strip: its button, and what draws the picture and the words on it.
    @MainActor
    private struct Name {
        let tab: ElementID
        let button: WebDOMView
        let face: WebChoiceFace

        func release() {
            face.release()
            button.release()
        }
    }

    /// The names in the tabs' order. A tab keeps its own wherever it comes to stand, so a press or the keyboard on it is never
    /// another's.
    private var names: [Name] = []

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
        var before = names
        names = elements.prefix(shown.count).map { tab in
            before.firstIndex { $0.tab == tab }.map { before.remove(at: $0) } ?? name(of: tab)
        }
        // Those gone go first: one that stays, moved past them, would let go of a press on it.
        let heldTheKeyboard = before.contains { WebRelay.holdsFocus($0.button.node) }
        for gone in before { gone.release() }
        for (index, name) in names.enumerated() {
            name.face.show(shown[index])
            WebRelay.insert(name.button.node, into: strip.node, at: index)
        }
        let asked = selection.ask(requested, among: elements)
        showSelected()
        // The keyboard on a tab gone comes to the tab shown: the arrows go on from there.
        if heldTheKeyboard, let next = selection.shown(among: names.count) { _ = WebRelay.focus(names[next].button.node) }
        return asked.tell
    }

    /// A button naming `tab` - its picture, then its words - which selects it.
    private func name(of tab: ElementID) -> Name {
        let button = WebDOMView(tag: "button")
        button.attribute("type", "button")
        button.attribute("role", "tab")
        button.attribute("class", "stateui-tab")
        button.listen("click") { [weak self] in
            guard let self, let index = names.firstIndex(where: { $0.tab == tab }) else { return }
            userSelected(index)
        }
        return Name(tab: tab, button: button, face: WebChoiceFace(on: button))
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
            name.button.attribute("aria-selected", index == shown ? "true" : "false")
            name.button.attribute("tabindex", index == shown ? "0" : "-1")
        }
    }

    override func release() {
        for name in names { name.release() }
        strip.release()
        pages.release()
        onSelection = nil
        super.release()
    }
}
