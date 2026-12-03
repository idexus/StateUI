// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A handle on a control: the object an act is performed through, kept beside the view's state and pinned on the
// control with `.control(_:)`.
// Design: docs/design/core/acts.md#a-handle-on-a-control

/// A handle on one control, kept in a state and pinned on the control it is for.
///
///     @State private var editor = Control<TextField>()
///
///     TextField($draft).control(editor)
///     Button("Edit").onClicked(policy: .ignoreWhileRunning) { try await editor.focus() }
///
/// The type is the control's, so the handle offers what that control can do: `focus()` on one that takes the
/// keyboard. A view hands its handle to a child as a plain property, `let editor: Control<TextField>`, and a model
/// may keep one beside its state.
///
/// A handle is pinned on one control. On none - `.control(_:)` not written, its view not shown yet or gone - an act
/// throws `StateUIError.controlOnNoView`; on several it throws `StateUIError.controlOnSeveralViews`, and says so
/// once as the views are shown. A handle put on another control answers for that one from then on, and no longer
/// for the first.
@MainActor
public final class Control<Target: View> {
    /// Where the control stands - untyped, because the tree holds it too.
    let address = ControlAddress()

    /// A handle pinned on nothing until `.control(_:)` puts it on a view and that view is shown.
    public nonisolated init() {}

    /// Performs `act` on the control the handle is pinned on - the control first, then the arguments the act
    /// declares - and answers as it declares. Throws before anything is sent where the handle is on no view or on
    /// several.
    @discardableResult
    func call<
        Owner: WornContract, each Argument: HostRepresentable, each Answer: HostRepresentable
    >(
        _ act: ElementAct<Owner, (repeat each Argument), (repeat each Answer)>,
        _ arguments: repeat each Argument
    ) async throws -> (repeat each Answer) {
        // The pin and the render it stands in, read in one step: the act is for the view standing now.
        let pinned = try address.target
        let seen = Renderer.shared.generation
        let reply = try await Renderer.shared.call(
            act.token, [pinned] + MemberValues.encode(repeat each arguments), seen: seen)
        return try MemberValues.answer(reply, of: act.token.name, as: repeat (each Answer).self)
    }
}
