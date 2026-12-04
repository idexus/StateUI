// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// The acts an application performs on its host, beside those the host performs itself, the same on every host:
/// each registered by its member and handed the values its contract declares - one on an element the control of the
/// element it names - and answered once it returns, or failed with why.
/// Design: docs/design/host/runtime.md#an-applications-own-acts
@_spi(Host) @MainActor public final class RegisteredActs<View> {
    /// What answers one act, and what it needs to answer it.
    public enum Performer {
        /// An act of the application's, given the values it was called with.
        case application(@MainActor ([MemberValue]) async throws -> [MemberValue])

        /// An act on one element, given that element's view and the values after the identity its handle put in
        /// argument 0.
        case element(@MainActor (View, [MemberValue]) async throws -> [MemberValue])
    }

    /// The performers, by the act.
    public private(set) var performers: [ActKey: Performer] = [:]

    /// No act registered.
    public init() {}

    /// Forgets the performer of `act`: a test takes away what it registered and leaves the others standing.
    public func forget(_ act: ActKey) {
        performers[act] = nil
    }

    /// Performs an act of the application's own with `perform`, handed the values its contract declares; a second
    /// registration replaces the first, and is said.
    public func add<Owner: ApplicationTier, each Argument: HostRepresentable, each Answer: HostRepresentable>(
        _ act: ElementAct<Owner, (repeat each Argument), (repeat each Answer)>,
        _ perform: @escaping @MainActor (repeat each Argument) async throws -> (repeat each Answer)
    ) {
        sayTwice(act.token)
        performers[act.token] = .application { values in
            guard let arguments = MemberValues.decode(values, as: repeat (each Argument).self) else {
                throw Self.miscalled(act.name, values, declaring: MemberValues.describe(repeat (each Argument).self))
            }
            let answer = try await perform(repeat each arguments)
            return MemberValues.encode(repeat each answer)
        }
    }

    /// Performs an act on an element with `perform`, handed the control `control` finds in the element's
    /// view and the values its contract declares; an element shown otherwise fails the call. A second
    /// registration replaces the first, and is said.
    public func add<
        Owner: WornContract, Made, each Argument: HostRepresentable, each Answer: HostRepresentable
    >(
        _ act: ElementAct<Owner, (repeat each Argument), (repeat each Answer)>,
        control: @escaping @MainActor (View) -> Made?,
        _ perform: @escaping @MainActor (Made, repeat each Argument) async throws -> (repeat each Answer)
    ) {
        sayTwice(act.token)
        performers[act.token] = .element { view, values in
            guard let made = control(view) else {
                throw ActFailure("`\(act.name)` acts on an element this host shows otherwise, "
                    + "and it performs on \(Made.self)")
            }
            guard let arguments = MemberValues.decode(values, as: repeat (each Argument).self) else {
                throw Self.miscalled(act.name, values, declaring: MemberValues.describe(repeat (each Argument).self))
            }
            let answer = try await perform(made, repeat each arguments)
            return MemberValues.encode(repeat each answer)
        }
    }

    /// Says that `act` already has a performer, which the one registered now replaces.
    private func sayTwice(_ act: ActKey) {
        if performers[act] != nil {
            Complaints.say("`\(act)` was registered twice: the second performer replaces the first.")
        }
    }

    /// Performs `call` where the application registered its act - one on an element handed the view `view` finds
    /// for the element it names - answering it through `core` once the performer returns, or failing it with why;
    /// whether the application registered the act.
    public func perform(
        _ call: HostActCall, in tree: MountedTree, core: CoreLink, view: @escaping (MountedElement) -> View?,
        log: @escaping (String) -> Void
    ) -> Bool {
        guard let performer = performers[call.act] else { return false }

        var reached: (id: ElementID, mount: UInt64)?
        if case .element = performer {
            do {
                let element = try tree.element(for: call)
                guard view(element) != nil else {
                    core.fail(call, "\(element.id) has no view", log: log)
                    return true
                }
                reached = (element.id, element.mount)
            } catch {
                core.fail(call, error.reason, log: log)
                return true
            }
        }
        // A performer may await; the call is answered once it returns. One on an element is handed its control as
        // it begins, the element found again by its number: the queue holds no control, and one that left fails.
        // Design: docs/design/host/runtime.md#an-applications-own-acts
        Task { @MainActor in
            do {
                switch performer {
                case .application(let perform): core.reply(call, try await perform(call.arguments))
                case .element(let perform):
                    guard let reached, let element = tree.root?.first(mount: reached.mount), let control = view(element) else {
                        return core.fail(call, "\(reached.map { "\($0.id)" } ?? "the view") left before its act began", log: log)
                    }
                    core.reply(call, try await perform(control, Array(call.arguments.dropFirst())))
                }
            } catch {
                core.fail(call, "\(error)", log: log)
            }
        }
        return true
    }

    /// Why a call carrying other values than its act declares fails.
    private static func miscalled(_ name: String, _ values: [MemberValue], declaring declared: String) -> ActFailure {
        ActFailure("`\(name)` was called with \(values.count) value(s), and its contract declares " + declared)
    }
}
