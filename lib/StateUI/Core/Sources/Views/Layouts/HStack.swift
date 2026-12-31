// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Creates an empty horizontal `Stack`, equivalent to `Stack(.horizontal)`.
@MainActor public func HStack() -> Stack { Stack(.horizontal) }

/// Arranges views in a horizontal row in reading order, like `Stack(.horizontal) { … }`.
///
///     HStack {
///         Text("Downloads")
///         Spacer()
///         Text("3 items")
///     }
///     .spacing(8)
///
/// The first child stands on the left in a left-to-right layout and on the right
/// in a right-to-left layout. Use `.wraps(true)` to continue onto another row
/// when the available width runs out.
///
/// - Parameter content: The views to arrange, in order.
@MainActor public func HStack<Content: Views>(@ViewBuilder content: @escaping () -> Content) -> Stack {
    Stack(.horizontal, content: content)
}
