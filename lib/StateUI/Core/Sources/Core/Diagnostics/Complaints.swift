// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Synchronization

// Where the library says an application handed it something it cannot use.
// Design: docs/design/core/diagnostics.md#complaints

/// What this library says, once a process, when an application hands it something it cannot use - a value held to
/// what it can be, a write refused. Each goes where the application routes them; else to the host's log, where the
/// host keeps one, else to the standard output.
///
///     Complaints.route { complaint in logger.notice("\(complaint)") }
public enum Complaints {
    /// Routes every complaint from now on to `hear`, called on the thread that complains - a `Complaint`, its
    /// words and the code naming it; nil sends them back to the host's log, or to the standard output where the
    /// host keeps none.
    public static func route(to hear: (@Sendable (Complaint) -> Void)?) {
        SaidOnce.shared.route(hear)
    }
}

/// Says, once per process, that a value an application handed this library was
/// not one it could use; the caller carries on with what it used instead. `code` names the complaint where it has
/// a code.
func complain(_ message: String, code: Complaint.Code? = nil) {
    WindowDiagnostics.current?.record(Complaint(code: code, message: message))
    SaidOnce.shared.say(message, code: code)
}

/// Whether anything said so far holds `words` - what a test asks.
func hasComplained(_ words: String) -> Bool {
    SaidOnce.shared.said(words)
}

@_spi(Host) extension Complaints {
    /// Routes every complaint the application routes nowhere to `log` - the host's own - instead of the standard
    /// output; nil sends them there again.
    /// Design: docs/design/core/diagnostics.md#complaints
    public static func routeByDefault(to log: (@Sendable (Complaint) -> Void)?) {
        SaidOnce.shared.routeByDefault(log)
    }

    /// Says `message` once a process, as the library says what an application handed it that it cannot use: what a
    /// host finds wrong with the tree it was given - under `code`, where the complaint has one.
    public static func say(_ message: String, code: Complaint.Code? = nil) {
        complain(message, code: code)
    }

    /// Says once a process, by the transition id and scope the application wrote, that the id crossing as `id`, in
    /// the scope crossing as `scope`, stood on more than one view of one page as one of them left and another came -
    /// none took over from another.
    /// Design: docs/design/views/transitions.md#a-shared-presentation
    @MainActor public static func sayRepeatedTransitionID(_ id: Int, scope: Int?) {
        complain(Renderer.shared.transitionNumbers.repeated(id: id, scope: scope))
    }
}
