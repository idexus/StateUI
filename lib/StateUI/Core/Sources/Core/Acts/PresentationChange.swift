// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// What a change of the presentation started, awaited apart from the writes that made it.
// Design: docs/design/core/channels.md#a-change-and-what-it-started

/// A change of the presentation as `Control.presentationChange(_:)` answers it: `applied()` waits until a host took
/// its writes, `settled()` for how the movements they started ended.
///
///     let closing = try panel.presentationChange { isOpen = false }
///     if try await closing.settled() == .settled { … }
///
/// The change watches what its writes started under the handle's view. It stops nothing, a movement started later
/// is no part of it, and it ends whether or not anybody waits.
@MainActor
public final class PresentationChange {
    private let delivery = AwaitedEnd<Bool>()
    private let result = AwaitedEnd<PresentationResult>()

    init() {}

    /// What the host answered so far, each nil until it has.
    var answered: (applied: Bool?, settled: PresentationResult?) {
        (delivery.ended, result.ended)
    }

    /// Waits until a host took the change's writes, and answers whether anything shows the handle's view: false
    /// where nothing does - the writes stand, and nothing of them was drawn.
    /// Answered already, it answers at once, as often as asked.
    ///
    /// - Throws: `CancellationError` where the waiting task is cancelled; the change goes on.
    @discardableResult
    public func applied() async throws -> Bool {
        try await delivery.value()
    }

    /// Waits until every movement the change's writes started under the handle's view has ended, and answers how.
    /// A movement started later does not prolong the wait. Answered already, it answers at once.
    ///
    /// - Throws: `CancellationError` where the waiting task is cancelled; the change and its movements go on.
    @discardableResult
    public func settled() async throws -> PresentationResult {
        try await result.value()
    }

    /// The host's word that the writes were applied; a host that went shows nothing.
    func land(applied reply: Reply) {
        guard case .finished(let values) = reply else {
            delivery.end(false)
            return
        }
        delivery.end(values.first?.number == 1)
    }

    /// The host's word of how the movements ended; a host that went shows nothing.
    func land(settled reply: Reply) {
        guard case .finished(let values) = reply, let coded = values.first?.number.flatMap(Self.result(coded:)) else {
            result.end(.notPresented)
            return
        }
        result.end(coded)
    }

    /// The number a result crosses as.
    static func code(of result: PresentationResult) -> Double {
        switch result {
        case .notPresented: 0
        case .settled: 1
        case .interrupted: 2
        }
    }

    private static func result(coded number: Double) -> PresentationResult? {
        [.notPresented, .settled, .interrupted].first { code(of: $0) == number }
    }
}

extension Control where Target: ViewProperties {
    /// Makes a change of the presentation and answers what to await of it: `update` writes the states, and the
    /// change watches every movement those writes start under the view this handle is pinned on.
    ///
    ///     @State private var panel = Control<Stack>()
    ///
    ///     let opening = try panel.presentationChange { isOpen = true }
    ///     try await opening.settled()
    ///
    /// - Parameter update: the writes, run at once, before this returns.
    /// - Returns: the change, to await its application and its end.
    /// - Throws: `StateUIError.controlOnNoView` or `.controlOnSeveralViews`; `.notPerformed` from a conversion's arithmetic,
    ///   and as the application's host is closing. `update` is not run then.
    public func presentationChange(_ update: () -> Void) throws -> PresentationChange {
        let pinned = try address.pinned
        guard !ConversionScope.running else {
            throw StateUIError.notPerformed(act: "presentationChange", reason: "a conversion's arithmetic makes no change")
        }
        guard HostTeardown.current == nil else {
            throw StateUIError.notPerformed(act: "presentationChange", reason: "the application's host is closing")
        }
        // A change made inside another's writes is that one's too.
        let board = Renderer.shared.board
        // The states converted from those it writes are sent with them; what was written before is no part of it.
        board.conversions.settle()
        let outer = board.recording
        board.recording = [:]
        update()
        board.conversions.settle()
        let written = board.recording ?? [:]
        board.recording = outer?.merging(written) { $0 | $1 }
        return Renderer.shared.change(at: pinned.place, of: pinned.runs, writing: written)
    }
}
