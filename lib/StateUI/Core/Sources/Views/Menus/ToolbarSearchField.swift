// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The bar's search a `SearchField` written on a bar is (`SearchField.barItem`), standing in a group of its own.
struct ToolbarSearchField: PlacedToolbarItem {
    /// The node it stands as.
    var node: Node

    /// The group it stands in alone.
    var alone = Node(contract: ToolbarGroupContract.self)

    /// Whether it stands on no bar: the field it was made of was written with what the bar's search cannot honor.
    var refused: Bool

    /// The bar's search `field` is.
    init(projecting field: SearchField) {
        let made = field.barItem()
        node = made.made
        refused = made.refused
    }
}
