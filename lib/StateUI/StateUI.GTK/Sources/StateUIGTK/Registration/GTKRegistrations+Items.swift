// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension GTKRegistrations {
    /// An ItemsView: GTK's own list view or grid view, which the host makes itself - its rows ask the tree for what
    /// they hold (`ItemHolders`). Its entries, layout and selection; the user's selecting, activating and reaching
    /// the end; and the cells it holds.
    static func items(_ registry: Registry<GTKView>) {
        registry.add(ItemsViewContract.self, madeByHost: GTKItemsView.self) { list in
            list.applies(
                ItemsViewContract.items, ItemsViewContract.itemsLayout, ItemsViewContract.selectionMode,
                ItemsViewContract.selectedItems, ItemsViewContract.endReachedWithin) { view, values in
                view.apply(
                    layout: values[ItemsViewContract.itemsLayout] ?? .list(),
                    mode: values[ItemsViewContract.selectionMode] ?? .none)
            }
            list.declares(ItemsViewContract.selectedItemsChanged)
            list.declares(ItemsViewContract.itemActivated)
            list.declares(ItemsViewContract.endReached)
            list.declares(ItemsViewContract.itemsReachChanged)
        }
    }
}
