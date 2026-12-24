// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// A sheet follows its page's size, whatever moved it: a row come, words grown, a height a state carries on its way.
/// Design: docs/design/host/pages.md#a-sheets-size
extension MountedElement {
    /// This element's `changed` values, or its children where nil, moved: where that can change how large the page of a
    /// sheet around it is, and the sheet stands as its page asks, the toolkit fits it again (`RuntimeToolkit.fitSheets`).
    func measureMoved(_ changed: Set<PropertyKey>? = nil) {
        guard let tree, tree.holdsSheets, !tree.sheetMeasured else { return }
        if let changed, changed.isSubset(of: Self.unmeasuredProperties) { return }

        var each: MountedElement? = self
        // A list's size is never its items'.
        while let element = each, element.type != .itemsView {
            if element.parent?.type == .sheet {
                tree.sheetMeasured = SheetSizeArithmetic.asks(element)
                return
            }
            each = element.parent
        }
    }

    /// This element came to the page of a sheet, or goes from it - `whole`, with all it holds, carried from one parent to
    /// another: a view taking the room it is given turns whether the page asks a size of its own (`SheetSizeArithmetic.asks`),
    /// so the sheets are presented again - by the chrome, which every host reads that as.
    func roomTakerCameOrWent(whole: Bool = false) {
        guard let tree, tree.holdsSheets, !tree.chromeTouched,
              NodeType.roomTakingTypes.contains(type) || whole && SheetSizeArithmetic.holdsARoomTaker(self)
        else { return }
        var each = parent
        while let holder = each {
            if holder.type == .sheet { return tree.chromeTouched = true }
            // In a list or a layout already there it turns nothing.
            if NodeType.roomTakingTypes.contains(holder.type) { return }
            each = holder.parent
        }
    }
}
