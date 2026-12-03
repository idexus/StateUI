// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension View {
    /// Pins a handle on this control, which is how an act reaches it.
    ///
    ///     @State private var editor = Control<TextField>()
    ///
    ///     TextField($draft).control(editor)
    ///     Button("Edit").onClicked(policy: .ignoreWhileRunning) { try await editor.focus() }
    ///
    /// A handle is not a key: a view wearing only a handle is still matched by where it was written, so rows keep
    /// wanting `.id()`, and the two compose - `.id("row-7").control(row)`. On a composed view, write it directly
    /// on the initializer's result. The handle answers for this control while it wears it; pinned on another, or
    /// taken off, it answers for this one no more.
    ///
    /// - Parameter handle: the handle the control answers to.
    public func control(_ handle: Control<Self>) -> Modified {
        modified { $0.control = handle.address }
    }
}
