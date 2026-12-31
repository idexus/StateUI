// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// `.onHostEvent`: an event of the application's an element hears while it stands.
// Design: docs/design/core/runs.md#an-element-hears-the-host

/// One `.onHostEvent` as a render wrote it.
struct HostEventDeclaration {
    let event: EventKey
    let handler: GatedValueHandler<[MemberValue]>
}

/// An element's subscription to one event, subscribed once and handing each raise to the last render's handler,
/// through that handler's gate - as an element's own event does.
@MainActor
final class HostEventRelay {
    let event: EventKey
    var handler: GatedValueHandler<[MemberValue]> {
        didSet { subscription?.hand(relayed(through: handler.policy)) }
    }
    private var subscription: HostEventSubscription?

    init(_ declaration: HostEventDeclaration) {
        event = declaration.event
        handler = declaration.handler
        subscription = HostEvents.subscribe(declaration.event, relayed(through: declaration.handler.policy))
    }

    /// What the subscription runs: the last render's handler, through `gate`.
    private func relayed(through policy: GatePolicy) -> GatedValueHandler<[MemberValue]> {
        GatedValueHandler(run: { [weak self] payload in try await self?.handler.run(payload) }, policy: policy)
    }

    /// Stops hearing, and supersedes the runs under way.
    func cancel() {
        subscription?.cancel()
        subscription = nil
    }
}
