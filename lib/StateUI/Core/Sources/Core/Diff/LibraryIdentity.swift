// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Who a view of the library's own making is - a layout's holder, a dot, what a popover shows for a value - told apart from an id
/// the author wrote in the same number or words, which an identity scope may keep.
/// Design: docs/design/core/identity-and-diffing.md#identity-across-branches
struct LibraryIdentity<Value: Hashable>: Hashable, CustomStringConvertible {
    let value: Value

    init(_ value: Value) { self.value = value }

    var description: String { String(describing: value) }
}
