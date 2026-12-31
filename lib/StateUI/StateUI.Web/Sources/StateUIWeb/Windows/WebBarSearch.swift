// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The search on one of the Web's bars, the window's or one laid out in a strip: the slot holding its field and the
/// magnifier it folds into, one shown at a time as the bar's fold says (`BarSearchFold`).
/// Design: docs/design/platforms/web/pages.md#a-bar-with-no-room
@MainActor
final class WebBarSearch: SearchHolding {
    /// Its part among the bar's: the slot and the magnifier.
    let part = WebDOMView(tag: "div")
    private let slot = WebDOMView(tag: "div")
    let button = WebDOMView(tag: "button")
    let close = WebDOMView(tag: "button")
    private let glyph = WebDOMView(tag: "span")

    /// Its field; nil for a bar holding no search.
    private(set) weak var field: WebDOMView?

    /// How it stands; nil for none.
    private(set) var standing: BarSearchFold.Standing?

    private var collapses = false
    private var fold = BarSearchFold()

    /// The bar it stands on, which says how its search stands, and what fits the bar again.
    private unowned let bar: WebDOMView
    private let fit: () -> Void

    /// The search of `bar`, whose own buttons `own` dresses, `fit` fitting the bar again as the search may stand
    /// otherwise.
    init(on bar: WebDOMView, own: WebOwnButtons, fit: @escaping () -> Void) {
        (self.bar, self.fit) = (bar, fit)
        part.attribute("class", "stateui-bar-search-part")
        slot.attribute("class", "stateui-bar-search")
        let words = CoreLink().chromeWords.search
        for (name, value) in [("type", "button"), ("aria-label", words), ("title", words)] { button.attribute(name, value) }
        glyph.attribute("class", "stateui-glyph")
        glyph.attribute("data-glyph", "search")
        WebRelay.insert(glyph.node, into: button.node, at: 0)
        WebRelay.insert(slot.node, into: part.node, at: 0)
        WebRelay.insert(button.node, into: part.node, at: 1)
        close.attribute("type", "button")
        close.attribute("aria-label", CoreLink().chromeWords.close)
        WebRelay.insert(close.node, into: slot.node, at: 0)
        own.follow(close)
        own.follow(button)
        close.listen("click") { [weak self] in (self?.field as? WebTextInputView)?.closeBarSearch() }
        button.listen("click") { [weak self] in self?.open() }
        // Opened from its magnifier, it folds again as it lets the keyboard go holding no words - whichever field stands
        // in the slot, heard once.
        slot.listen("focusout") { [weak self] in
            guard let self, let field = self.field, !field.isReleased else { return }
            fold.letKeyboardGo(holding: WebRelay.value(of: field.node))
            self.fit()
        }
        stand(nil)
    }

    /// Holds `field` as the bar's search, always folded where it `collapses`; none for nil.
    func show(_ field: WebDOMView?, collapses: Bool) {
        self.collapses = collapses
        guard field !== self.field else { return }
        (self.field as? any BarHeldSearch)?.leaves(self)
        letGoOfSearch()
        guard let field else { return }
        (field as? any BarHeldSearch)?.stands(on: self)
        self.field = field
        WebRelay.insert(field.node, into: slot.node, at: 0)
        searchTurned()
    }

    /// Lets its field go as another bar takes the search, holding none; what it draws around it is drawn again next time.
    /// Design: docs/design/host/pages.md#a-bars-search
    func letGoOfSearch() {
        if let field, !field.isReleased { WebRelay.detach(field.node) }
        field = nil
        fold = BarSearchFold()
        stand(nil)
    }

    /// Its magnifier takes input as its field does; words the program wrote under no keyboard open or fold it.
    func searchTurned() {
        guard let field, !field.isReleased else { return }
        let disabled = (field as? WebTextInputView)?.takesInput == false
        button.attribute("disabled", disabled ? "" : nil)
        close.attribute("disabled", disabled ? "" : nil)
        if !WebRelay.holdsFocus(field.node) { fold.letKeyboardGo(holding: WebRelay.value(of: field.node)) }
        fit()
    }

    /// Stands the search and as many of the bar's `groups` as fit beside it, `fits` trying a standing on the bar.
    func fit(groups: Int, title position: TitlePosition = .automatic, fits: (BarFit.Standing) -> Bool) -> BarFit.Standing {
        guard let field else {
            stand(nil)
            return BarFit.standing(groups: groups, title: position, fits: fits)
        }
        let holding = !WebRelay.value(of: field.node).isEmpty
        let isEdited = WebRelay.holdsFocus(field.node)
        // How it stands folded while the bar tries a standing: opened where it was, holds words or is typed into - a field
        // hidden for the trial would let the keyboard go.
        let folded: BarSearchFold.Standing = fold.isOpened || holding || isEdited ? .opened : .folded
        let found = fold.standing(
            groups: groups, title: position, holdingWords: holding, isEdited: isEdited, collapses: collapses
        ) { trial, asField in
            stand(asField ? .field : folded)
            return fits(trial)
        }
        stand(found.search)
        return found.bar
    }

    /// Shows the field or the magnifier as `standing` says, or neither.
    private func stand(_ standing: BarSearchFold.Standing?) {
        self.standing = standing
        part.setShown(standing != nil)
        slot.setShown(standing == .field || standing == .opened)
        button.setShown(standing == .folded)
        close.setShown(standing == .opened)
        bar.attribute("data-search", standing == .opened ? "opened" : standing == .field ? "field" : nil)
    }

    /// The user pressed the magnifier: the field opens, holding the keyboard.
    private func open() {
        fold.open()
        fit()
        if let field { _ = WebRelay.focus(field.node) }
    }

    func release() {
        for view in [glyph, button, close, slot, part] { view.release() }
    }
}
