// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIGTK

/// A cell of an ItemsView: a StateUI panel set as a list item's child, holding one entry's subtree placed by the
/// layer's arithmetic; GTK measures it, and it answers with the room its entry takes. Its margins are the room the
/// host layer gives its entry (`ItemsSpans`).
/// Design: docs/design/platforms/gtk/items.md#a-cell
@MainActor
final class GTKItemCell: GTKSingleChildView, ItemHolder {
    /// The identity held, where the cell holds one.
    private(set) var identity: String?

    /// The entry whose subtree the cell shows, where it shows one.
    private(set) weak var shown: MountedElement?

    /// Whether the cell is as tall as the list, and asks for its width - in a row.
    var across = false

    /// The entry's place in the list as its list item says it now - entries come and go before it with the cell bound; nil
    /// while it shows none.
    var place: Int? {
        guard identity != nil, let row else { return nil }
        let place = gtk_list_item_get_position(row)
        return place == GTK_INVALID_LIST_POSITION ? nil : Int(place)
    }

    /// The list item the cell stands in, which the screen reader names the row by.
    var row: OpaquePointer?

    /// The cells of the list the cell stands in.
    weak var holders: ItemHolders?
    private var named = ""

    /// GTK keeps a cell past the view aside, unmapped, its view at the place it last had.
    var standsInItsList: Bool { gtk_widget_get_mapped(widget) != 0 }

    func hold(_ identity: String, _ item: MountedElement?) -> Bool {
        self.identity = identity
        shown = item
        return setItems(item?.gtk.layoutItem.map { [$0] } ?? [])
    }

    func letGo() {
        identity = nil
        shown = nil
        setItems([])
    }

    /// Arranges the entry, and names the row by what it says, where that changed: the screen reader reads a row by
    /// its name alone (`MountedElement.spokenWords`).
    override func arrange(in bounds: Rect) {
        super.arrange(in: bounds)
        let words = shown?.spokenWords ?? ""
        guard words != named, let row else { return }
        named = words
        gtk_list_item_set_accessible_label(row, words)
    }

    /// The room around the entry, in the reading direction.
    func keep(_ margin: ItemsSpans.Margin) {
        gtk_widget_set_margin_start(widget, GTKPixels.margin(margin.start))
        gtk_widget_set_margin_top(widget, GTKPixels.margin(margin.top))
        gtk_widget_set_margin_end(widget, GTKPixels.margin(margin.end))
    }

    /// A cell whose entry is still on its way keeps the room the list's items last took: measured of nothing, every
    /// cell would fit in view at once, and the list would ask for every entry (`ItemHolders.contentSize`).
    override func contentSize(width: Double?, height: Double? = nil) -> Size {
        guard let holders = holders else { return super.contentSize(width: width, height: height) }
        return holders.contentSize(of: self, across: across, width: width, showing: shown != nil && !items.isEmpty) {
            super.contentSize(width: width, height: height)
        }
    }
}
