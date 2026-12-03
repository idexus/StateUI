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
/// keyboard, `goBack()` on a web view, `scroll(to:)` on a list. A view hands its handle to a child as a plain
/// property, `let editor: Control<TextField>`, and a model may keep one beside its state.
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

    /// Where each control the handle is pinned on stands, the keys from the root down to it: one place for a
    /// handle an act can go through, none or several otherwise.
    @_spi(Host) public var places: [[ElementID]] { address.pins.map(\.place) }

    /// Performs an act of the control's contract on the control the handle is pinned on - the control first, then
    /// the arguments the contract declares - and answers with the values it declares.
    ///
    ///     extension Control where Target == TrafficLight {
    ///         func flash(times: Int) async throws {
    ///             try await call(TrafficLightContract.flash, times)
    ///         }
    ///     }
    ///
    /// An application performs an act of its own control this way: the host half registers a performer under the
    /// act's name and turns the identity back into the control. Both halves or neither - an act this side sends
    /// alone is one no performer can resolve. An act of the application itself, of no control, is
    /// `application.call`.
    ///
    /// - Parameters:
    ///   - act: the member, written with its contract.
    ///   - arguments: its arguments, in the order the contract declares them.
    /// - Returns: the answer, as the contract declares it.
    /// - Throws: before anything is sent, `StateUIError.controlOnNoView` or `.controlOnSeveralViews`, and
    ///   `.notAnAct` where the control the handle is pinned on does not take `act`; `.notPerformed` where the
    ///   host could not perform it, `.unreadableAnswer` where it answered otherwise than declared, and
    ///   `CancellationError` in a run a later event, its task's cancellation or its element leaving superseded.
    @discardableResult
    public func call<
        Owner: WornContract, each Argument: HostRepresentable, each Answer: HostRepresentable
    >(
        _ act: ElementAct<Owner, (repeat each Argument), (repeat each Answer)>,
        _ arguments: repeat each Argument
    ) async throws -> (repeat each Answer) {
        // The pin and the render it stands in, read in one step: the act is for the view standing now.
        let pinned = try address.target(taking: act, of: Owner.self, named: act.token.name)
        let seen = Renderer.shared.generation
        let reply = try await Renderer.shared.call(
            act.token, [pinned] + MemberValues.encode(repeat each arguments), seen: seen)
        return try MemberValues.answer(reply, of: act.token.name, as: repeat (each Answer).self)
    }
}
