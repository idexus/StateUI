// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Observation
import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// One field of a record through the real display cycle: two views handed the field share one channel and one
/// sample, the user's take lands in the record, and an edit of another field leaves the movement as it runs.
@MainActor
final class PartCycleTests: XCTestCase {
    /// A slider and a bar on one field. A reset of the record sends both the same way, frame for frame; a title
    /// typed half way changes nothing of the progress's travel; the thumb taken writes the record's progress and
    /// keeps its title.
    func testAFieldsViewsTravelTogetherAndItsNeighborLeavesThemBe() throws {
        let model = Model()
        shared = model
        defer { shared = nil }
        Renderer.shared.setApplication(FormApplication())
        let clock = WoundClock()
        let runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()
        let root = try XCTUnwrap(runtime.tree.root)
        let (slider, bar) = (try XCTUnwrap(root.first(type: .slider)), try XCTUnwrap(root.first(type: .rectangle)))
        let field = try XCTUnwrap(root.first(type: .textField))
        let thumb = try XCTUnwrap(slider.driven[.value])
        XCTAssertEqual(thumb.state, bar.driven[.opacity]?.state, "the slider and the bar wear one state")
        XCTAssertEqual(runtime.stateChannels.count, 1, "one field, one channel")
        // The law declared for the field, which its channel travels under.
        let laws = Renderer.shared.motionDeclarations
        laws.declare([model.$draft.progress.law(.eased(.milliseconds(200), curve: .linear))], by: ObjectIdentifier(model), at: "a test")
        laws.settle()

        let text = try XCTUnwrap(field.driven[.text])
        model.draft = Draft(title: "Hull", progress: 1)
        runtime.pump.turn()

        var shown: [Double] = []
        while clock.time < 400 {
            clock.time += 16
            runtime.displayCycle.frame(now: clock.time)
            runtime.pump.turn()
            shown.append(slider.number(.value) ?? .nan)
            XCTAssertEqual(bar.number(.opacity), slider.number(.value), "the two views of one field parted")

            if clock.time == 96 {
                XCTAssertEqual(HostBoundary.value(for: text), .string("Hull"), "the record's write reached the field")
                // Another field typed while this one travels.
                XCTAssertTrue(HostBoundary.report(.string("Hythe"), through: text, origin: .user))
            }
        }
        XCTAssertEqual(model.draft.title, "Hythe")
        XCTAssertTrue(shown.contains { $0 > 0.2 && $0 < 1 }, "the progress traveled: \(shown.prefix(8))")
        XCTAssertEqual(shown, shown.sorted(), "the title typed half way sent the progress back or began it again")
        XCTAssertEqual(shown.last, 1)

        XCTAssertTrue(runtime.take([0.3], through: thumb))
        runtime.pump.turn()
        XCTAssertEqual(model.draft.progress, 0.3, "the user's take landed in the record")
        XCTAssertEqual(model.draft.title, "Hythe", "with its title kept")
        XCTAssertEqual(bar.number(.opacity), 0.3, "and the bar stands where the thumb was put")
    }
}

extension PartCycleTests {
    /// A movement of a model's property, animated by the real channel, when the state comes to hold another model
    /// half way: the waiter hears `.detached` at once, the slider stands where the new model does, and what the
    /// channel says of the old run afterwards answers nobody a second time.
    func testAnotherModelEndsARunTheChannelAnimatesAsDetachedOnce() throws {
        let model = Model()
        shared = model
        defer { shared = nil }
        Renderer.shared.setApplication(PlayerApplication())
        let clock = WoundClock()
        let runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()
        let slider = try XCTUnwrap(runtime.tree.root?.first(type: .slider))

        let run = try XCTUnwrap(model.$player.progress.motionChannel).move(to: 0.8, .eased(.milliseconds(400), curve: .linear))
        runtime.pump.turn()
        for _ in 0..<6 {
            clock.time += 16
            runtime.displayCycle.frame(now: clock.time)
            runtime.pump.turn()
        }
        let half = try XCTUnwrap(slider.number(.value))
        XCTAssertTrue(half > 0.2 && half < 0.8, "the channel animates the old model's run: \(half)")
        XCTAssertNil(run.resultSoFar)

        model.player = Player(progress: 0.5)
        XCTAssertEqual(run.resultSoFar, .detached, "the run was the old model's")
        runtime.pump.turn()

        for _ in 0..<40 {
            clock.time += 16
            runtime.displayCycle.frame(now: clock.time)
            runtime.pump.turn()
        }
        XCTAssertEqual(slider.number(.value), 0.5, "the new model's progress, and nothing of the old run after it")
        XCTAssertEqual(run.resultSoFar, .detached, "answered once")
    }
}

/// A model of the kind another package ships.
@MainActor @Observable
private final class Player {
    var progress: Double

    init(progress: Double = 0.2) {
        self.progress = progress
    }
}

/// The record.
private struct Draft {
    var title = ""
    var progress = 0.2
}

/// Who owns it.
@MainActor
private final class Model {
    @State var draft = Draft()
    @State var player = Player()
}

/// The model the page under test shows.
@MainActor private var shared: Model? {
    get { held }
    set { held = newValue ?? Model() }
}

@MainActor private var held = Model()

private struct FormApplication: Application {
    var body: some Scene { WindowGroup { FormPage() } }
}

private struct FormPage: View {
    var body: some View {
        VStack {
            TextField(held.$draft.title)
            Slider(held.$draft.progress)
            Rectangle().opacity(held.$draft.progress)
        }
    }
}

private struct PlayerApplication: Application {
    var body: some Scene { WindowGroup { PlayerPage() } }
}

private struct PlayerPage: View {
    var body: some View {
        Slider(held.$player.progress)
    }
}
