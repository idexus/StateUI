// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One act the application called, for a native host to perform.
///
/// The application calls through `application.call`, `application.tell` or a handle's
/// `call`; the library adds its own - a save, a failed handler. The host
/// takes the call with `HostBoundary.takeActCalls()` and answers one that
/// carries a completion with `HostBoundary.reply(_:with:)` or
/// `HostBoundary.fail(_:reason:)`.
@_spi(Host) public struct HostActCall: Sendable {
    /// The act's token.
    public let act: ActKey

    /// Typed arguments, in the order the act declares them.
    public let arguments: [MemberValue]

    /// The negative id the answer quotes back, or nil when nobody waits.
    public let completion: Int?

    /// The generation of the last render its caller had seen as it called through a handle: the act is for the view
    /// standing then, and a host performs it on none made by a later render. Nil for an act no handle sent.
    /// Design: docs/design/core/acts.md#an-act-is-for-the-view-its-caller-saw
    public let seen: Int32?

    init(act: ActKey, arguments: [MemberValue], completion: Int?, seen: Int32? = nil) {
        self.act = act
        self.arguments = arguments
        self.completion = completion
        self.seen = seen
    }
}
