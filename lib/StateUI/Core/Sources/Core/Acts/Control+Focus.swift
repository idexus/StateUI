// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// The keyboard's focus, as an act on one control.
// Design: docs/design/core/acts.md#focus-and-the-keyboard

extension Control where Target: FocusElement {
    /// Puts the keyboard on this control.
    ///
    ///     @State private var email = Control<TextField>()
    ///
    ///     TextField($address).control(email)
    ///     Button("Edit").onClicked(policy: .ignoreWhileRunning) { try await email.focus() }
    ///
    /// - Returns: true when the control took the focus. False is an ordinary answer, not a failure: a control that
    ///   is disabled, or has nothing to focus, refuses it.
    /// - Throws: `StateUIError.controlOnNoView` or `.controlOnSeveralViews` before anything is sent, and
    ///   `.notPerformed` where its view left before the host performed it.
    @discardableResult
    public func focus() async throws -> Bool {
        try await call(FocusElementContract.focus)
    }
}
