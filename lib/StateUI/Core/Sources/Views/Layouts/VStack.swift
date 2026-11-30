// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Creates an empty vertical `Stack`, equivalent to `Stack(.vertical)`.
@MainActor public func VStack() -> Stack { Stack(.vertical) }

/// Arranges views in a column from top to bottom, like `Stack(.vertical) { … }`.
///
///     VStack {
///         Text("Downloads")
///         Text("3 items")
///     }
///     .spacing(8)
///
/// Use `.wraps(true)` with a finite available height to continue into another
/// column. Wrapped columns follow the layout's reading direction.
///
/// - Parameter content: The views to arrange, in order.
@MainActor public func VStack<Content: Views>(@ViewBuilder content: @escaping () -> Content) -> Stack {
    Stack(.vertical, content: content)
}
