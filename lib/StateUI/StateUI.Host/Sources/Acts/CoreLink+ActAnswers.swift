// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// How a host answers the acts the application calls, the same on every host: a reply with its values, or a failure
/// with the reason - so a caller never waits on an act nobody performs.
/// Design: docs/design/host/runtime.md#acts
extension CoreLink {
    /// Answers `call` with `values`, where a caller waits on it.
    public func reply(_ call: HostActCall, _ values: [MemberValue]) {
        if let completion = call.completion { reply(completion, with: values) }
    }

    /// Ends `call`, which something later took over: a caller waiting on it throws `CancellationError`.
    public func cancel(_ call: HostActCall) {
        if let completion = call.completion { cancel(completion) }
    }

    /// Fails `call` with `reason`: a caller waiting on it throws the reason, and one nobody waits on is told to `log`.
    public func fail(_ call: HostActCall, _ reason: String, log: (String) -> Void) {
        if let completion = call.completion {
            fail(completion, reason: reason)
        } else {
            log(reason)
        }
    }
}
