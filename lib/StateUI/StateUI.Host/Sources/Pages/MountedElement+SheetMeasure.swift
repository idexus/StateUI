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
}
