// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// The typed host boundary carries every part of the sparse patch. A native
/// host may ignore a capability it has not implemented yet, but the boundary
/// must not make that capability impossible to add.
@MainActor
final class HostRenderTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    func testAHostPatchCarriesTheWholeSparseChange() throws {
        var child = HostPatch(id: .numbered(8), type: .text)
        child.fresh = true
        child.properties[.text] = .string("Ready")

        var patch = HostPatch(id: .named("save"), type: .button)
        patch.replace = true
        patch.fresh = true
        patch.properties[.text] = .string("Save")
        patch.clearedProperties = [.margin]
        patch.layoutMotion = HostLayoutMotion(
            law: .spring(response: .milliseconds(240), damping: 0.8),
            lanes: [.x, .height])
        patch.describedMotions[.opacity] = HostDescribedMotion(law: .eased(.milliseconds(120), curve: .linear))
        patch.driven = .replace([
            .opacity: HostStateAttachment(state: 17, direction: .inOut, door: .animated, laneKind: .number),
        ])
        patch.events = .replace([.clicked: 23])
        patch.children = .arranged([child])

        XCTAssertEqual(patch.id, .named("save"))
        XCTAssertEqual(patch.type, .button)
        XCTAssertTrue(patch.replace)
        XCTAssertEqual(patch.properties[.text], .string("Save"))
        XCTAssertEqual(patch.clearedProperties, [.margin])
        XCTAssertEqual(patch.layoutMotion?.law.kind, .spring(milliseconds: 240, damping: 0.8))
        XCTAssertEqual(patch.layoutMotion?.lanes, [.x, .height])
        XCTAssertEqual(patch.describedMotions[.opacity]?.law.milliseconds, 120)

        guard case .replace(let driven, _)? = patch.driven else {
            return XCTFail("expected a complete driven-state replacement")
        }
        XCTAssertEqual(driven[.opacity]?.state, 17)
        XCTAssertEqual(driven[.opacity]?.direction, .inOut)
        XCTAssertEqual(driven[.opacity]?.door, .animated)

        guard case .replace(let events)? = patch.events else {
            return XCTFail("expected a complete event replacement")
        }
        XCTAssertEqual(events[.clicked], 23)

        guard case .arranged(let children) = patch.children else {
            return XCTFail("expected a complete child arrangement")
        }
        let carriedChild = try XCTUnwrap(children.first)
        XCTAssertEqual(carriedChild.id, .numbered(8))
        XCTAssertEqual(carriedChild.type, .text)
        XCTAssertEqual(carriedChild.properties[.text], .string("Ready"))
    }

    func testAHostPatchDistinguishesUnchangedFromEmptyReplacements() {
        let unchanged = HostPatch(id: .numbered(1), type: .button)

        XCTAssertNil(unchanged.driven)
        XCTAssertNil(unchanged.events)
        guard case .unchanged = unchanged.children else {
            return XCTFail("an absent child field must mean unchanged")
        }

        var cleared = HostPatch(id: .numbered(1), type: .button)
        cleared.driven = .replace([:])
        cleared.events = .replace([:])
        cleared.children = .arranged([])

        guard case .replace(let driven, _)? = cleared.driven else {
            return XCTFail("expected an empty driven-state replacement")
        }
        XCTAssertTrue(driven.isEmpty)

        guard case .replace(let events)? = cleared.events else {
            return XCTFail("expected an empty event replacement")
        }
        XCTAssertTrue(events.isEmpty)

        guard case .arranged(let children) = cleared.children else {
            return XCTFail("expected an empty child arrangement")
        }
        XCTAssertTrue(children.isEmpty)

        var sparse = HostPatch(id: .numbered(1), type: .button)
        sparse.children = .changed([HostPatch(id: .numbered(2), type: .text)])

        guard case .changed(let changed) = sparse.children else {
            return XCTFail("expected only the changed descendant")
        }
        XCTAssertEqual(changed.map(\.id), [.numbered(2)])
    }

    /// A PATCH SAYING ANY ONE THING IS SENT: its parent leaves out only a patch that names its element and says
    /// nothing, so each field telling the host something keeps it - a field none of these names fails here.
    func testAPatchSayingAnyOneThingIsNotEmpty() {
        let saying: [String: (inout HostPatch) -> Void] = [
            "replace": { $0.replace = true },
            "scopedIdentity": { $0.scopedIdentity = true },
            "wrapsContent": { $0.wrapsContent = false },
            "properties": { $0.properties[.text] = .string("Ready") },
            "clearedProperties": { $0.clearedProperties = [.text] },
            "driven": { $0.driven = .replace([:]) },
            "consumed": { $0.consumed = .replace([]) },
            "canvas": { $0.canvas = .clear },
            "layout": { $0.layout = .clear },
            "interaction": { $0.interaction = .clear },
            "events": { $0.events = .replace([:]) },
            "children": { $0.children = .arranged([]) },
            "frames": { $0.frames = .replace(nil) },
        ]
        for (field, say) in saying.sorted(by: { $0.key < $1.key }) {
            var patch = HostPatch(id: .numbered(1), type: .button)
            let baseline = PatchDump.text(patch)
            say(&patch)
            XCTAssertNotEqual(PatchDump.text(patch), baseline, "the comparison missed \(field)")
            XCTAssertFalse(patch.isEmpty, "a patch saying only its \(field) was left out")
        }

        // Told too, with values a test cannot make bare; the rest name the element or ride with its properties.
        let toldElsewhere: Set = ["menuKey", "layoutMotion"]
        let naming: Set = ["id", "type", "fresh", "describedMotions"]
        let fields = Set(Mirror(reflecting: HostPatch(id: .numbered(1), type: .button)).children.compactMap(\.label))
        XCTAssertEqual(fields, Set(saying.keys).union(toldElsewhere).union(naming))
    }

    func testFreshAndCoveredPatchesAreDistinguishable() {
        let baseline = HostPatch(id: .numbered(42), type: .canvas)
        var change = baseline
        change.fresh = true
        XCTAssertNotEqual(PatchDump.text(baseline), PatchDump.text(change))
        change = baseline
        change.driven = .cover([])
        XCTAssertNotEqual(PatchDump.text(baseline), PatchDump.text(change))
        let cover = PatchDump.text(change)
        change.driven = .replace([:])
        XCTAssertNotEqual(cover, PatchDump.text(change))
    }

    /// A VIEW WRAPPING ITS CONTENT SAYS SO ON ITS COMPLETE ELEMENT, AND ONCE: a scope and an inset tell it, a later
    /// description changing nothing tells nothing again, and a layout never tells it.
    func testAViewWrappingItsContentSaysSoOnce() {
        let scope = { VStack { Text("Row") }.identityScope(keeping: [1]).node }
        let renders = Renders()
        XCTAssertEqual(renders.render(scope()).wrapsContent, true, "an identity scope")
        XCTAssertNil(renders.render(scope()).wrapsContent, "said once")
        let inset = Text("Body").safeAreaInset(edge: .bottom) { Text("Composer") }
        XCTAssertEqual(Renders().render(inset.node).wrapsContent, true, "an inset")
        XCTAssertNil(Renders().render(ZStack { Text("A"); Text("B") }.node).wrapsContent, "a layout")
    }

    func testANativeHostReadsAndReportsTwoWayText() throws {
        let name = State("Ada")
        let renders = Renders()
        let patch = renders.render(TextField(name.projectedValue).node)

        guard case .replace(let driven, _)? = patch.driven else {
            return XCTFail("expected the TextField's state attachment")
        }

        let binding = try XCTUnwrap(driven[.text])

        XCTAssertEqual(HostBoundary.value(for: binding), .string("Ada"))
        XCTAssertTrue(HostBoundary.report(.string("Grace"), through: binding))
        XCTAssertEqual(name.wrappedValue, "Grace")
    }

    func testANativeHostRefusesAReportThroughAnOutOnlyAttachment() throws {
        let caption = State("Waiting")
        let renders = Renders()
        let patch = renders.render(Text(caption.projectedValue).node)

        guard case .replace(let driven, _)? = patch.driven else {
            return XCTFail("expected the Text's state attachment")
        }

        let binding = try XCTUnwrap(driven[.text])

        XCTAssertEqual(binding.direction, .out)
        XCTAssertFalse(HostBoundary.report(.string("Changed"), through: binding))
        XCTAssertEqual(caption.wrappedValue, "Waiting")
    }

    func testANativeHostCyclePublishesAnApplicationStateWrite() throws {
        let caption = State("Waiting")
        let renders = Renders()
        let patch = renders.render(Text(caption.projectedValue).node)

        guard case .replace(let driven, _)? = patch.driven else {
            return XCTFail("expected the Text's state attachment")
        }

        let binding = try XCTUnwrap(driven[.text])
        caption.projectedValue.wrappedValue = "Ready"

        XCTAssertTrue(HostBoundary.cyclesPending)

        let cycle = HostBoundary.cycle(now: 100, reducesMotion: false)

        XCTAssertEqual(
            cycle.changes,
            [HostStateChange(state: binding.state, changed: ~0, value: .string("Ready"), crossing: 1)])
        XCTAssertFalse(cycle.continues)
        XCTAssertFalse(HostBoundary.cyclesPending)
    }

    func testANativeHostMovesTheApplicationSessionPhase() {
        HostBoundary.setApplicationPhase(.background)
        XCTAssertEqual(StandardEnvironment.application.phase, .background)

        HostBoundary.setApplicationPhase(.inactive)
        XCTAssertEqual(StandardEnvironment.application.phase, .inactive)
    }

    /// A native host gives the core the reader of its store, which a state under a key reads - by the key's name and
    /// its value's kind - as it is first made, or, made before, as the reader comes.
    func testANativeHostGivesTheReaderOfItsStore() {
        PersistentStore.shared.forgetAll()
        defer { PersistentStore.shared.forgetAll() }
        let early = State(wrappedValue: "light", persistentKey: PersistentKey<String>("host.theme"))

        HostBoundary.readsKept { name, kind in
            switch (name, kind) {
            case ("host.theme", .string): .string("dark")
            case ("host.count", .integer): .number(4)
            default: nil
            }
        }

        XCTAssertEqual(early.wrappedValue, "dark")
        XCTAssertEqual(State(wrappedValue: 0, persistentKey: PersistentKey<Int>("host.count")).wrappedValue, 4)
    }

    func testANativeHostDecodesAndEncodesChannelLanesWithoutTheirLayout() throws {
        let described = HostChannelLanes(
            value: [0.25, 0.5, 0.75, 1],
            destination: [1, 0.75, 0.5, 0.25],
            velocity: [4, 3, 2, 1],
            law: .spring(response: .milliseconds(260), damping: 0.82),
            completion: -17,
            stopped: 3)

        let decoded = try XCTUnwrap(HostBoundary.channelLanes(from: HostBoundary.value(of: described)))

        XCTAssertEqual(decoded, described)
    }

    func testANativeHostRejectsMalformedChannelBookkeeping() {
        XCTAssertNil(HostBoundary.channelLanes(from: .lanes([
            0, 1, 0,
            0, 0, 0,
            0,
            .infinity,
        ])))
        XCTAssertNil(HostBoundary.channelLanes(from: .lanes([
            0, 1, 0,
            0, 0, 0,
            0,
            -1,
        ])))
    }

    func testANativeHostReportsOnlyTheLaneGroupsItMoved() throws {
        let fade = State(wrappedValue: 0.0)
        let renders = Renders()
        let patch = renders.render(Text("moving").opacity(fade.projectedValue)
            .motionLaw(.eased(.milliseconds(400), curve: .linear), for: fade.projectedValue).node)

        guard case .replace(let driven, _)? = patch.driven else {
            return XCTFail("expected the opacity state attachment")
        }

        let binding = try XCTUnwrap(driven[.opacity])
        let before = try XCTUnwrap(HostBoundary.value(for: binding))
        let lanes = try XCTUnwrap(HostBoundary.channelLanes(from: before))
        let frame = HostChannelLanes(
            value: [0.4],
            destination: [0.9],
            velocity: [2.5],
            law: lanes.law,
            completion: lanes.completion,
            stopped: lanes.stopped)

        XCTAssertTrue(HostBoundary.report(frame, updating: .frame, through: binding, at: 16))
        let sample = try XCTUnwrap(fade.projectedValue.channelSample)
        XCTAssertEqual(
            [sample.value, sample.destination, sample.velocity], [0.4, 0.9, 2.5],
            "the sample is the channel's own word of the frame, whole")
        XCTAssertEqual(sample.time, .milliseconds(16))
        XCTAssertEqual(fade.wrappedValue, 0, "a frame report does not replace the destination")

        XCTAssertTrue(HostBoundary.report(frame, updating: .position, through: binding))
        XCTAssertEqual(fade.wrappedValue, 0.9, "the user's take is the state's destination")
    }

    /// A landing the host reports in the frame after the program wrote a new
    /// destination speaks of the destination before it: the program's write
    /// stands, and crosses on the next cycle. A snap's value stands against a
    /// frame the same way.
    func testAChannelReportLeavesWhatTheProgramWroteSinceTheHostRead() throws {
        let fade = State(wrappedValue: 0.0)
        let renders = Renders()
        let patch = renders.render(Text("moving").opacity(fade.projectedValue)
            .motionLaw(.eased(.milliseconds(400), curve: .linear), for: fade.projectedValue).node)

        guard case .replace(let driven, _)? = patch.driven else {
            return XCTFail("expected the opacity state attachment")
        }

        let binding = try XCTUnwrap(driven[.opacity])
        let standing = try XCTUnwrap(HostBoundary.channelLanes(from: XCTUnwrap(HostBoundary.value(for: binding))))
        _ = HostBoundary.cycle(now: 0, reducesMotion: false)

        fade.wrappedValue = 0.9
        let landing = HostChannelLanes(
            value: [0.4], destination: [0.4], velocity: [0],
            law: standing.law, completion: standing.completion, stopped: standing.stopped)

        XCTAssertTrue(HostBoundary.report(landing, updating: .position, through: binding))
        XCTAssertEqual(fade.wrappedValue, 0.9, "the destination the program wrote")
        XCTAssertEqual(fade.projectedValue.channelSample?.value, 0.4, "where the host landed")

        let crossed = HostBoundary.cycle(now: 16, reducesMotion: false).changes.first { $0.state == binding.state }
        let lanes = try XCTUnwrap(crossed.flatMap { HostBoundary.channelLanes(from: $0.value) })
        XCTAssertEqual(lanes.destination, [0.9], "the host hears it")

        fade.projectedValue.land(0.2)
        let frame = HostChannelLanes(
            value: [0.5], destination: [0.9], velocity: [1],
            law: standing.law, completion: standing.completion, stopped: standing.stopped)

        XCTAssertTrue(HostBoundary.report(frame, updating: .frame, through: binding))
        XCTAssertEqual(fade.projectedValue.shown, 0.2, "the value the program snapped to")
        XCTAssertEqual(fade.wrappedValue, 0.2)
    }

    /// A host answers a movement's waiter with how its run ended, once: a second word finds nobody waiting. Each
    /// result crossing as its own is `MotionRunTests`'.
    func testANativeHostCompletesAnAwaitedMovementThroughTheTypedBoundary() {
        let run = MotionRun()
        let completion = Renderer.shared.book { run.land($0) }

        XCTAssertTrue(HostBoundary.complete(completion, as: .superseded))
        XCTAssertEqual(run.resultSoFar, .superseded)
        XCTAssertFalse(HostBoundary.complete(completion, as: .reached))
        XCTAssertEqual(run.resultSoFar, .superseded, "one result, the first")
    }

    /// The tally a host prints to count leaks is the renderer's own count: a
    /// render adds one, and `alive` is every rendered element standing now.
    func testTheTallyReadsTheRenderersOwnCounts() {
        let before = HostBoundary.tally
        _ = HostBoundary.render(baseline: 0)
        let after = HostBoundary.tally

        XCTAssertEqual(after.renders, before.renders + 1)
        XCTAssertEqual(after.alive, Renderer.shared.liveNodes)
    }
}
