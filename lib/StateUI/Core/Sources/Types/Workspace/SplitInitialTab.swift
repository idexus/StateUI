// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One opening a layout makes once, named by a key its arrangements place it with.
public struct SplitInitialTab<Item: SplitItem> {
    let key: String
    let item: Item

    /// An opening of `item`, which an arrangement's groups name as `key`.
    public init(_ key: String, _ item: Item) {
        self.key = key
        self.item = item
    }
}
