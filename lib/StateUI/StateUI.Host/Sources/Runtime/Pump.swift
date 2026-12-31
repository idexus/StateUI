// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// What a turn shows and performs through: the runtime, for the toolkit's windows and its acts.
@MainActor protocol TurnPresenter: AnyObject {
    /// Shows what a render changed around the mounted tree: the windows, their pages and their chrome, where
    /// `touchedChrome` says it changed what they are made of.
    func presentRendered(touchedChrome: Bool)

    /// Performs an act the application called, on the interface its handler changed.
    func perform(_ call: HostActCall)
}

/// One turn of a runtime, in the order every runtime keeps: the jobs a resumed handler left, a pending cycle, a
/// render when the core needs one and the cycle it asks for, the handlers it raised, then the acts.
/// Design: docs/design/host/runtime.md#one-turn
@_spi(Host) @MainActor public final class Pump {
    /// What a turn shows and performs through.
    weak var presenter: (any TurnPresenter)?

    /// The handlers a turn raises, in their order.
    public let handlers: HandlerDispatch

    private let core: CoreLink
    private let intake: PatchIntake
    private let tree: MountedTree
    private let displayCycle: DisplayCycle
    private let now: () -> Double
    private let log: (String) -> Void

    /// Whether a turn runs, and whether one was asked for while it ran.
    private var turning = false
    private var again = false

    /// Whether turns wait for the platform's first window: a host whose windows come after its start holds them, so
    /// the scene a window the platform kept opens is built with what it kept. `HostRuntime.connectWindow` lets them
    /// run.
    public var waitsForFirstWindow = false

    /// Turns over `tree`, with `log` hearing a drift the intake refused.
    public init(
        core: CoreLink,
        intake: PatchIntake,
        tree: MountedTree,
        displayCycle: DisplayCycle,
        now: @escaping () -> Double,
        log: @escaping (String) -> Void
    ) {
        self.core = core
        self.intake = intake
        self.tree = tree
        self.displayCycle = displayCycle
        self.now = now
        self.log = log
        handlers = HandlerDispatch(core: core, intake: intake)
    }

    /// Runs a turn, and another while one asks for it. A turn asked for inside the user's transaction runs once
    /// the transaction is over.
    /// Design: docs/design/host/runtime.md#the-handlers-order
    public func turn() {
        guard !handlers.inTransaction, !waitsForFirstWindow else { return }
        guard !turning else {
            again = true
            return
        }

        turning = true
        repeat {
            again = false
            step()
        } while again
        turning = false
    }

    /// Runs a turn where the core or the waiting handlers have anything for one - what a turn after each pass of
    /// the platform's loop asks.
    /// Design: docs/design/host/runtime.md#the-turn-on-apple
    public func turnIfWanted() {
        if core.wantsTurn || handlers.hasQueued { turn() }
    }

    /// Raises a native event's handler, then a turn; one raised while a patch applies, or inside the user's
    /// transaction, waits for it.
    public func dispatch(_ handler: Int32, payload: [MemberValue] = [], ended: (@MainActor () -> Void)? = nil) {
        if HostProbe.timed(.events, { handlers.raise(handler, payload: payload, ended: ended) }) { turn() }
    }

    /// Runs `body` as the user's transaction: the handlers it raises run in order once it is over, and one turn
    /// then renders everything it changed.
    public func performUserTransaction(_ body: () -> Void) {
        guard handlers.transaction(body), !intake.isApplying else { return }

        turn()
    }

    private func step() {
        _ = HostProbe.timed(.jobs) { core.runJobs() }

        if tree.root != nil, core.cyclesAsked {
            displayCycle.drain(now: now())
        }

        // While a frame hears the user its cycle is still to come: the render waits for it, so what the render
        // finds changed is handled reading what the frame's engines made of it.
        // Design: docs/design/host/runtime.md#one-frame
        let needsRender = tree.root == nil || core.needsRender
        let defersRender = needsRender && displayCycle.isHearing && tree.root != nil
        if needsRender && !defersRender {
            render()

            // The cycle the render asks for runs before the turn ends: a layout's run stands with the views it places.
            // Design: docs/design/host/runtime.md#one-turn
            if tree.root != nil, core.cyclesAsked {
                displayCycle.drain(now: now())
            }

            let created = tree.root?.takeCreatedHandlers() ?? []
            for handler in created {
                _ = HostProbe.timed(.events) { core.dispatch(handler) }
            }
            if !created.isEmpty {
                again = true
                return
            }
        }

        // The acts land on the interface their handler changed: a turn that raised handlers renders again first.
        if HostProbe.timed(.events, { handlers.raiseQueued() }) {
            again = true
            return
        }

        guard !defersRender else { return }
        let calls = core.takeActCalls()
        if !calls.isEmpty {
            displayCycle.whenPresented { [weak self] in
                for call in calls { self?.presenter?.perform(call) }
            }
        }
    }

    /// Applies the core's render; a drifted one is asked for whole, once.
    private func render() {
        let rendered = HostProbe.timed(.render) { core.render(baseline: intake.baseline) }

        tree.returnsAs = rendered.returnsAs
        tree.changes.begin(rendered.changes, in: tree)
        var reads = rendered.shownReadings
        if !intake.take(rendered.root, generation: rendered.generation, apply: { patch in
            HostProbe.timed(.apply) { tree.apply(patch, complete: rendered.complete) }
        }) {
            log("the interface drifted and is asked for whole: \(intake.lastDrift ?? "")")
            let complete = core.render(baseline: 0)
            tree.returnsAs = complete.returnsAs
            reads = complete.shownReadings
            intake.take(complete.root, generation: complete.generation, apply: {
                tree.apply($0, complete: complete.complete)
            })
        }
        tree.changes.close()
        if let reads { tree.shownReads.set(reads, in: tree.root) }

        // The channels presented, the readings are told: one that begins is handed what its view shows at rest.
        displayCycle.presentStateChannels()
        let touchedChrome = tree.takeChromeTouched()
        HostProbe.timed(.chrome) { presenter?.presentRendered(touchedChrome: touchedChrome) }
        // A toolbar standing in content shows its bar again where a render changed what it holds.
        for toolbar in tree.takeTouchedToolbars() { toolbar.showAgainWhatItHolds() }
    }
}
