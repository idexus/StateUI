// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIWinUI

/// A cell of an ItemsView: a StateUI panel the relay stands in an `ItemContainer`, holding one entry's subtree placed
/// by the layer's arithmetic. WinUI measures it, and it answers with the room its entry takes.
/// Design: docs/design/platforms/winui/items.md#a-cell
@MainActor
final class WinUIItemCell: WinUISingleChildView, ItemHolder {
    /// The identity held, where the cell holds one.
    private(set) var identity: String?

    /// The entry whose subtree the cell shows, where it shows one.
    private(set) weak var shown: MountedElement?

    /// Whether the cell is as tall as the list, and asks for its width - in a row.
    var across = false

    /// The list the cell stands in, which names its row.
    weak var owner: WinUIItemsView?

    /// What the row was last named.
    private var named: String?

    func hold(_ identity: String, _ item: MountedElement?) {
        self.identity = identity
        guard showsAnew(item, viewShowing: !items.isEmpty) else { return }
        shown = item
        setItems(item?.winUI.layoutItem.map { [$0] } ?? [])
    }

    func letGo() {
        identity = nil
        shown = nil
        setItems([])
    }

    /// Arranges the entry, and names the row by what it says, where that changed: Narrator reads a row by its
    /// container's name alone (`MountedElement.spokenWords`).
    override func arrange(in bounds: Rect) {
        super.arrange(in: bounds)
        let words = shown?.spokenWords ?? ""
        guard words != named, let owner else { return }
        named = words
        stateui_winui_items_name(owner.list.handle, number, words)
    }

    /// In a row a cell is as tall as the row: WinUI's stack stands each cell at the height it asks.
    override func measure(width: Double, height: Double) -> Size {
        let size = super.measure(width: width, height: height)
        guard across, height.isFinite else { return size }
        return Size(width: size.width, height: height)
    }

    /// A cell whose entry is still on its way keeps the room the list's items last took: measured of nothing, every
    /// cell would fit in view at once, and the list would ask for every entry (`ItemHolders.contentSize`).
    override func contentSize(width: Double?, height: Double? = nil) -> Size {
        guard let holders = owner?.holders else { return super.contentSize(width: width, height: height) }
        return holders.contentSize(of: self, across: across, width: width, showing: shown != nil && !items.isEmpty) {
            super.contentSize(width: width, height: height)
        }
    }
}
