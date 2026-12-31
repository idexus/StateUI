// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A cell of an ItemsView: one for each entry, holding the entry's subtree while it is near the list's view, and
/// keeping the room it took while it holds none - a row's before its entry first comes.
/// Design: docs/design/platforms/web/items.md#a-cell-an-entry
@MainActor
final class WebItemCell: WebLayoutView, ItemHolder {
    /// The identity held, where the cell holds one.
    private(set) var identity: String?

    /// The entry whose subtree the cell shows, where it shows one.
    private(set) weak var shown: MountedElement?

    /// The identity the cell stands for in the list, whether it holds it or not.
    let entry: String

    /// A press on the cell, taken as a button takes one.
    var press = ButtonPress()

    /// Only a pointer released over the cell can leave its tap for the browser's counted click.
    var acceptsPointerClick = false

    var optionID: String { "stateui-option-\(serial)" }

    init(_ entry: String) {
        self.entry = entry
        super.init(arrangement: .single)
        attribute("class", "stateui-item")
    }

    /// Whether the list runs across, so a cell keeps its width rather than its height while it holds nothing; the
    /// room kept along the other way goes as the list turns.
    var across = false {
        didSet { if across != oldValue { style(oldValue ? "min-width" : "min-height", nil) } }
    }

    /// What the cell last placed its entry by.
    private var taken: LayoutValues?

    func hold(_ identity: String, _ item: MountedElement?) -> Bool {
        self.identity = identity
        shown = item
        let placed = item?.web.placedElement, values = placed?.element.layoutValues
        guard placed?.view !== children.first || values != taken else { return false }
        taken = values
        if placed != nil { keep(nil) }
        setItems(placed.map { item in [(item.view!, { [weak item] in item?.element.layoutValues ?? LayoutValues() })] } ?? [])
        return true
    }

    /// The room the cell took, read before the cells going with it changed anything.
    private var measured: Size?

    /// Reads the room the cell takes, which it keeps once it lets its entry go: read with every cell going in one
    /// frame before any lets go, no read waits for the browser to lay out another's change.
    func measureRoom() {
        measured = children.isEmpty ? nil : WebRelay.size(of: node)
    }

    /// The cell lets its entry go, keeping the room it took: the cells after it stand where they stood.
    func letGo() {
        identity = nil
        (shown, taken) = (nil, nil)
        defer { measured = nil }
        guard !children.isEmpty else { return }
        keep(measured ?? WebRelay.size(of: node))
        setItems([])
    }

    /// The room the cell keeps while it holds nothing; nil for its entry's own.
    private func keep(_ room: Size?) {
        style(across ? "min-width" : "min-height", room.flatMap { WebCSS.pixels(across ? $0.width : $0.height) })
    }
}
