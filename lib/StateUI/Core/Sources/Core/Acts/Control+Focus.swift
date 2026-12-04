// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// The keyboard's focus, as an act on one control.
// Design: docs/design/core/acts.md#focus-and-the-keyboard

extension Control where Target: FocusElement {
    /// Puts the keyboard on this control, in its own window. Whether a window standing behind comes to the front
    /// with it is the platform's: Windows brings it forward, macOS, iPadOS and GNOME leave it where it stands.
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

    /// Takes the focus off this control, which is what closes the keyboard it opened.
    ///
    ///     Button("Done").onClicked(policy: .ignoreWhileRunning) { try await email.unfocus() }
    ///
    /// For a keyboard whose control is not known here - a Done button above a form of several fields - use
    /// `WindowSession.hideOnScreenKeyboard()`, which asks the window.
    ///
    /// - Throws: `StateUIError.controlOnNoView` or `.controlOnSeveralViews` before anything is sent, and
    ///   `.notPerformed` where its view left before the host performed it.
    public func unfocus() async throws {
        try await call(FocusElementContract.unfocus)
    }
}
