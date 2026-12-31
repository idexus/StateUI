// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A list's handle scrolls to an item named as the list's own items are.
// Design: docs/design/core/acts.md#a-lists-handle-finds-its-item

extension Control {
    /// Scrolls the list until `item` stands where `alignment` says, as the platform scrolls.
    ///
    ///     @State private var list = Control<ItemsView<Int>>()
    ///
    ///     ItemsView(0..<500) { Text("Row \($0)") }.control(list)
    ///     Button("Top", policy: .cancelPrevious) { try await list.scroll(to: 0, alignment: .start) }
    ///
    /// The list finds the item itself among the items it holds now, whatever section holds it and whether or not
    /// it is in view. The call returns once the item stands there, its row built: the next line finds it.
    ///
    /// - Parameters:
    ///   - item: the item, by the identity the list's items have.
    ///   - alignment: where in the list's view the item is to stand.
    /// - Throws: `StateUIError.controlOnNoView` or `.controlOnSeveralViews` first, then `.noItem` where the list
    ///   holds no such item or `.ambiguousItem` for a repeated ID, before sending a request.
    ///   Throws `.notPerformed` where its view left before the host
    ///   performed it; `CancellationError` where a later scroll, the user moving the list, or the item or the list
    ///   leaving ended it before the item stood.
    public func scroll<ID>(to item: ID, alignment: ScrollAlignment = .nearest) async throws
    where Target == ItemsView<ID> {
        // The token the live list wrote for the item; no described identity stands in for a missing one.
        guard let matches = try address.pinned.items?(item), let identity = matches.first else {
            throw StateUIError.noItem("\(item)")
        }
        guard matches.count == 1 else { throw StateUIError.ambiguousItem("\(item)") }
        try await call(ItemsViewContract.scrollTo, identity, alignment)
    }
}
