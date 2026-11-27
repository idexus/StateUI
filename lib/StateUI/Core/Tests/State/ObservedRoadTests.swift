// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// The objects a part of a model is read past: a model inside a model, a model exchanged on the way, two spellings
// of one property, and what a read and a conversion's arithmetic may not do to it.
// Design: docs/design/core/state.md#an-observable-model

import Observation
import XCTest
@_spi(Host) @testable import StateUI

/// A model nothing isolates, of the kind another package ships, so a key path through it crosses threads.
private final class Track: Observable, @unchecked Sendable {
    private let registrar = ObservationRegistrar()
    private var held: String
    var writes = 0

    init(_ title: String) { held = title }

    var title: String {
        get {
            registrar.access(self, keyPath: \.title)
            return held
        }
        set {
            registrar.withMutation(of: self, keyPath: \.title) {
                held = newValue
                writes += 1
            }
        }
    }
}

/// A value nothing compares.
private struct Info {
    var text = "info"
}

/// A model that holds another.
private final class Deck: Observable, @unchecked Sendable {
    private let registrar = ObservationRegistrar()
    private var held: Track
    private var heldInfo = Info()

    init(_ track: Track) { held = track }

    var track: Track {
        get {
            registrar.access(self, keyPath: \.track)
            return held
        }
        set {
            registrar.withMutation(of: self, keyPath: \.track) { held = newValue }
        }
    }

    var info: Info {
        get {
            registrar.access(self, keyPath: \.info)
            return heldInfo
        }
        set {
            registrar.withMutation(of: self, keyPath: \.info) { heldInfo = newValue }
        }
    }
}

/// A record that holds a model.
private struct Holder {
    var model: Track
}

/// A model of one number, and the model that holds it.
private final class Dial: Observable, @unchecked Sendable {
    private let registrar = ObservationRegistrar()
    private var held: Double

    init(_ level: Double) { held = level }

    var level: Double {
        get {
            registrar.access(self, keyPath: \.level)
            return held
        }
        set {
            registrar.withMutation(of: self, keyPath: \.level) { held = newValue }
        }
    }
}

private final class Rigging: Observable, @unchecked Sendable {
    private let registrar = ObservationRegistrar()
    private var held: Dial

    init(_ dial: Dial) { held = dial }

    var dial: Dial {
        get {
            registrar.access(self, keyPath: \.dial)
            return held
        }
        set {
            registrar.withMutation(of: self, keyPath: \.dial) { held = newValue }
        }
    }
}

/// A body that reads a field nothing compares.
private struct InfoReader: View {
    @Binding var deck: Deck
    let pass: Int

    var body: some View {
        Text($deck.info.wrappedValue.text + String(pass)).id("info")
    }
}

/// What a test holds as an element would: the sources a build made or found.
private final class Holding {
    var sources: [AnyObject] = []
}

@MainActor
final class ObservedRoadTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearStates()
        Renderer.shared.clearInvalidation()
    }

    private func find(_ id: String, in patch: HostPatch) -> HostPatch? {
        if patch.id == .manual(id) { return patch }

        return patch.children.lazy.compactMap { self.find(id, in: $0) }.first
    }

    /// The tie a host would be handed the text of the field `id` on.
    private func text(_ id: String, in patch: HostPatch) throws -> HostStateAttachment {
        let number = try XCTUnwrap(find(id, in: patch)?.driven?.attachments[.text]?.state)
        let image = try XCTUnwrap(Renderer.shared.storage(of: number))

        return HostStateAttachment(state: number, direction: .inOut, door: try XCTUnwrap(image.door), laneKind: image.laneKind)
    }

    /// WHAT THE HOST SAYS OF A MODEL EXCHANGED INSIDE ITS MODEL IS THE OLD ONE'S, though the exchange's own word is
    /// still on its way: the report is refused and the new model's setter does not run.
    func testAReportMadeBeforeAModelInsideAModelWasHeardIsRefused() async throws {
        let deck = State(Deck(Track("a")))
        let renders = Renders()
        let field = try text(
            "field", in: renders.render(VStack { TextField(deck.projectedValue.track.title).id("field") }.node))
        _ = Renderer.shared.hostCycle(now: 0, reducesMotion: false)
        let new = Track("b")

        deck.wrappedValue.track = new
        let taken = HostBoundary.report(.string("late"), through: field, origin: .user)

        XCTAssertFalse(taken, "said of the track before")
        XCTAssertEqual([new.title, String(new.writes)], ["b", "0"])
        await settle()
        _ = renders
    }

    /// A ROOT EXCHANGED FOR ONE HOLDING THE SAME MODEL IS HEARD FROM THEN ON: the new root's own exchange of its
    /// model reaches the part, and so does what that model says after.
    func testARootExchangedOverASharedModelIsHeardFromThenOn() async {
        let shared = Track("p")
        let (first, second) = (Deck(shared), Deck(shared))
        let deck = State(first)
        let held = Holding()
        let source = DerivationScope.collect(into: &held.sources) { deck.projectedValue.track.title.storage }
        XCTAssertEqual(source.value, "p")

        deck.wrappedValue = second
        await settle()
        let other = Track("q")
        second.track = other
        await settle()
        XCTAssertEqual(source.value, "q", "the new root's write of its track went unheard")

        other.title = "q2"
        await settle()
        XCTAssertEqual(source.value, "q2")
    }

    /// A BUILD THAT ONLY READS A FIELD NOTHING COMPARES ASKS FOR NOTHING: its model's word is what says it changed.
    func testAReadOfAFieldNothingComparesAsksForNoRender() async {
        let deck = State(Deck(Track("a")))
        let renders = Renders()

        renders.render(InfoReader(deck: deck.projectedValue, pass: 0).node)
        Renderer.shared.clearInvalidation()
        renders.render(InfoReader(deck: deck.projectedValue, pass: 1).node)

        XCTAssertTrue(Renderer.shared.pendingChanges.isEmpty, "a build that only read asked for a render")
        XCTAssertFalse(Renderer.shared.needsRender)

        deck.wrappedValue.info = Info(text: "said")
        await settle()
        XCTAssertFalse(Renderer.shared.pendingChanges.isEmpty, "the model's word still asks for its reader")
    }

    /// A SPELLING THAT HEARS TAKES THE PLACE OF ONE THAT DOES NOT: `$holder[dynamicMember: \.model.title]` shown
    /// first, `$holder.model.title` still writes its model and follows it.
    func testASpellingThatHearsTakesThePlaceOfOneThatDoesNot() async throws {
        let model = Track("a")
        let holder = State(Holder(model: model))
        let renders = Renders()
        let patch = renders.render(VStack {
            TextField(holder.projectedValue[dynamicMember: \.model.title]).id("silent")
            TextField(holder.projectedValue.model.title).id("field")
        }.node)
        let field = try text("field", in: patch)

        XCTAssertTrue(HostBoundary.report(.string("typed"), through: field, origin: .user))
        XCTAssertEqual(model.title, "typed", "the observed spelling writes nothing back")

        model.title = "outside"
        await settle()
        let image = try XCTUnwrap(Renderer.shared.storage(of: field.state))
        XCTAssertEqual(String(carried: Renderer.shared.board.read(image, lanes: String.lanes)), "outside")
        _ = renders
    }

    /// MODELS EXCHANGED BACK AND FORTH ARE EACH HEARD ONCE: a hearing still armed in a model is found when the
    /// part comes back to it.
    func testModelsExchangedBackAndForthAreEachHeardOnce() async {
        let (first, second) = (Deck(Track("a")), Deck(Track("b")))
        let deck = State(first)
        let held = Holding()
        let source = DerivationScope.collect(into: &held.sources) { deck.projectedValue.track.title.storage }
        _ = source
        let armed = ObjectHearing.armed

        for _ in 0..<5 {
            deck.wrappedValue = second
            deck.wrappedValue = first
        }
        await settle()

        XCTAssertLessThanOrEqual(ObjectHearing.armed - armed, 2, "each return armed another hearing")
    }

    /// A CONVERSION'S ARITHMETIC WRITES NO MODEL: a write past an object is refused there as a state's is.
    func testAConversionsArithmeticWritesNoModel() {
        let track = Track("a")
        let deck = State(Deck(track))
        let level = State(0.5)
        let held = Holding()
        let title = deck.projectedValue.track.title

        let doubled = DerivationScope.collect(into: &held.sources) {
            level.projectedValue.convert { value -> Double in
                title.wrappedValue = "changed"
                return value * 2
            }
        }
        XCTAssertEqual(doubled.wrappedValue, 1)

        XCTAssertEqual(track.title, "a", "a conversion's arithmetic wrote a model")
        XCTAssertTrue(hasComplained("inside a conversion's arithmetic"), "and it is said")
    }

    /// A MODEL EXCHANGED INSIDE ITS MODEL ENDS THE HANDLE TAKEN ON ITS PROPERTY, the road written step by step: a
    /// command through it moves nothing of the new model.
    func testAHandleTakenOnAModelInsideAModelEndsWithIt() async throws {
        let rig = State(Rigging(Dial(0.1)))
        let binding = rig.projectedValue.dial.level
        let renders = Renders()
        renders.render(VStack { Slider(binding).id("thumb") }.node)
        _ = Renderer.shared.hostCycle(now: 0, reducesMotion: false)
        let channel = try XCTUnwrap(binding.motionChannel)
        let new = Dial(0.9)

        rig.wrappedValue.dial = new
        await settle()

        XCTAssertThrowsError(try channel.stop(), "the handle was the dial's before")
        _ = try? channel.move(to: 0.2)
        XCTAssertEqual(new.level, 0.9)
        _ = renders
    }
}
