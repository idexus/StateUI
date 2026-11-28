// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// An act: something the host performs on its native objects, described here and
// queued for the host with the id of whoever waits for it.
// Design: docs/design/core/acts.md#an-act-is-a-member

/// Performs an act of the application's and answers as its contract declares: `ApplicationSession.call(_:_:)`, which
/// the library's own acts call too.
func callAct<Owner: ApplicationTier, each Argument: HostRepresentable, each Answer: HostRepresentable>(
    _ act: ElementAct<Owner, (repeat each Argument), (repeat each Answer)>,
    _ arguments: repeat each Argument
) async throws -> (repeat each Answer) {
    let reply = try await Renderer.shared.call(act.token, MemberValues.encode(repeat each arguments))
    return try MemberValues.answer(reply, of: act.token.name, as: repeat (each Answer).self)
}

/// Asks the host to perform an act of the application's without waiting for it: `ApplicationSession.tell(_:_:)`.
@MainActor
func tellAct<Owner: ApplicationTier, each Argument: HostRepresentable, Answer>(
    _ act: ElementAct<Owner, (repeat each Argument), Answer>,
    _ arguments: repeat each Argument
) {
    Renderer.shared.send(act.token, MemberValues.encode(repeat each arguments), completion: nil)
}
