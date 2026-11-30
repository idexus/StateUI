// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A cell of an ItemsView: the relay's `StateUIItemCell`, which the recycler measures and places, holding one entry's
/// subtree placed by the layer's arithmetic. A tap on an item's cell goes to its list.
/// Design: docs/design/platforms/android/items.md#a-cell
@MainActor
final class AndroidItemCell: AndroidSingleChildView, ItemHolder {
    /// The view's click is its own - its list's selection - which a press on it leaves be.
    override var ownsClick: Bool { true }

    /// The identity held, where the cell holds one.
    private(set) var identity: String?

    /// The entry whose subtree the cell shows, where it shows one.
    private(set) weak var shown: MountedElement?

    /// The list the cell stands in.
    weak var list: AndroidItemsView?

    /// Whether the cell is as tall as the list, and asks for its width - in a row.
    var across = false

    /// A cell of an item, shown selected on the theme's accent as the highlight of a selected item
    /// (`SelectionHighlight`), or of a header or a footer.
    init(item: Bool) {
        super.init(making: { number in
            let context = AndroidRuntime.context
            let accent = UInt32(bitPattern: Java.callStaticInt(JavaAPI.environment, JavaAPI.accent, .object(context)))
            return Java.new(
                JavaAPI.itemCell, JavaAPI.newItemCell, .object(context), .long(number), .bool(item),
                .int(Int32(bitPattern: SelectionHighlight.argb(over: accent))))
        })
        if item { listen(JavaAPI.setOnClickListener) }
    }

    func hold(_ identity: String, _ item: MountedElement?) {
        self.identity = identity
        guard showsAnew(item, viewShowing: !items.isEmpty) else { return }
        shown = item
        setItems(item?.android.layoutItem.map { [$0] } ?? [])
    }

    func letGo() {
        identity = nil
        shown = nil
        setItems([])
    }

    /// A cell whose entry is still on its way keeps the room the list's items last took: measured of nothing, every
    /// cell would fit in view at once, and the recycler would ask for every entry (`ItemHolders.contentSize`).
    override func contentSize(width: Double?, height: Double? = nil) -> Size {
        guard let holders = list?.holders else { return super.contentSize(width: width, height: height) }
        return holders.contentSize(of: self, across: across, width: width, showing: shown != nil && !items.isEmpty) {
            super.contentSize(width: width, height: height)
        }
    }

    override func clicked() {
        guard let identity else { return }
        list?.tapped(identity)
    }
}
