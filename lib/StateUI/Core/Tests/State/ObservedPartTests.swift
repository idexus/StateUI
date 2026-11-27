// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// The fields of a model another package owns, heard through Swift's Observation: a control edits one, a reader of
// one hears that one alone, a change made behind the library's back arrives, and another model is another model.

import Observation
import Synchronization
import XCTest
@_spi(Host) @testable import StateUI

/// A model of the kind another package ships, written out by hand so its setters can be counted and bent.
@MainActor
private final class Player: Observable {
    private let registrar = ObservationRegistrar()
    private var held = (title: "", progress: 0.0, volume: 0.5)

    /// How many times each setter ran.
    var writes = (title: 0, progress: 0)

    /// Whether the progress is kept in tenths, and whether a title's write also turns the volume down.
    var rounds = false
    var mutes = false

    /// What the progress's setter does once it has written - a model that puts another in its own place.
    var afterProgress: (() -> Void)?

    init(title: String = "", progress: Double = 0) {
        held.title = title
        held.progress = progress
    }

    var title: String {
        get {
            registrar.access(self, keyPath: \.title)
            return held.title
        }
        set {
            registrar.withMutation(of: self, keyPath: \.title) {
                held.title = newValue
                writes.title += 1
            }
            if mutes { volume = 0 }
        }
    }

    var progress: Double {
        get {
            registrar.access(self, keyPath: \.progress)
            return held.progress
        }
        set {
            registrar.withMutation(of: self, keyPath: \.progress) {
                held.progress = rounds ? (newValue * 10).rounded() / 10 : newValue
                writes.progress += 1
            }
            afterProgress?()
        }
    }

    var volume: Double {
        get {
            registrar.access(self, keyPath: \.volume)
            return held.volume
        }
        set {
            registrar.withMutation(of: self, keyPath: \.volume) { held.volume = newValue }
        }
    }
}

/// A model nothing isolates, written from any thread - which a binding's hearing cannot follow safely.
private final class Loose: Observable, Sendable {
    private let registrar = ObservationRegistrar()
    private let held = Mutex(0.0)

    var level: Double {
        get {
            registrar.access(self, keyPath: \.level)
            return held.withLock { $0 }
        }
        set {
            registrar.withMutation(of: self, keyPath: \.level) { held.withLock { $0 = newValue } }
        }
    }
}

/// How many times each closure of a form was built.
private final class Counts {
    var form = 0
    var title = 0
    var progress = 0
}

/// A form over two fields, whoever's they are.
private struct EditorFields: View {
    @Binding var title: String
    @Binding var progress: Double
    let counts: Counts

    var body: some View {
        counts.form += 1
        return VStack {
            TextField($title).id("field")
            Slider($progress).id("slider")
        }
    }
}

private struct TitleReader: View {
    @Binding var title: String
    let counts: Counts

    var body: some View {
        counts.title += 1
        return Text(title).id("title")
    }
}

private struct ProgressReader: View {
    @Binding var progress: Double
    let counts: Counts

    var body: some View {
        counts.progress += 1
        return Text(String(progress)).id("progress")
    }
}

/// The form and its readers over a model somebody else owns - or over nothing of it.
private struct PlayerEditor: View {
    @Binding var player: Player
    let counts: Counts
    var shown = true

    var body: some View {
        VStack {
            if shown {
                EditorFields(title: $player.title, progress: $player.progress, counts: counts)
                TitleReader(title: $player.title, counts: counts)
                ProgressReader(progress: $player.progress, counts: counts)
            } else {
                Text("nothing of the player")
            }
        }
    }
}

@MainActor
final class ObservedPartTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearStates()
        Renderer.shared.clearInvalidation()
    }

    /// The element `id` anywhere in a patch.
    private func find(_ id: String, in patch: HostPatch) -> HostPatch? {
        if patch.id == .manual(id) { return patch }

        for child in patch.children {
            if let found = find(id, in: child) { return found }
        }
        return nil
    }

    /// Renders again what the writes since the last render asked for, and nothing else.
    private func rendersWhatWasWritten(_ renders: Renders) {
        let changed = Renderer.shared.pendingChanges

        Renderer.shared.clearInvalidation()
        renders.revisit(changed: changed)
    }

    /// The form over `player`, rendered, with the numbers its two controls are tied by.
    private func form(
        over player: State<Player>, _ counts: Counts, _ renders: Renders
    ) throws -> (field: Int32, slider: Int32) {
        let patch = renders.render(PlayerEditor(player: player.projectedValue, counts: counts).node)

        return (
            try XCTUnwrap(find("field", in: patch)?.driven?.attachments[.text]?.state),
            try XCTUnwrap(find("slider", in: patch)?.driven?.attachments[.value]?.state))
    }

    /// What the state carried under `number` holds, as this side last wrote it or the host last reported it.
    private func held<Value: CarriedValue>(_ number: Int32, as _: Value.Type) -> Value? {
        guard let image = Renderer.shared.storage(of: number) else { return nil }

        return Value(carried: Renderer.shared.board.read(image, lanes: Value.lanes))
    }

    /// The channel of the state carried under `number`, as its lanes lie.
    private func standing(_ number: Int32) -> ChannelLanes<Double>? {
        guard let image = Renderer.shared.storage(of: number) else { return nil }

        return ChannelLanes<Double>(carried: Renderer.shared.board.read(image, lanes: ChannelLanes<Double>.lanes))
    }

    // MARK: - The form

    /// THE FORM A RECORD'S FIELDS TAKE EDITS A MODEL'S: each report lands in its own property, its setter run
    /// once, and the model's own write - nobody's binding in it - reaches the controls and the readers of that
    /// property alone, the next one as the first.
    func testAFormEditsAModelsFieldsAndHearsItsOwnWrites() async throws {
        let (player, counts, renders) = (State(Player()), Counts(), Renders())
        let ties = try form(over: player, counts, renders)
        let model = player.wrappedValue

        typed(ties.field, "Hull")
        dragged(ties.slider, to: 0.4)
        XCTAssertEqual(model.title, "Hull")
        XCTAssertEqual(model.progress, 0.4)
        XCTAssertEqual([model.writes.title, model.writes.progress], [1, 1], "one report, one run of the setter")
        rendersWhatWasWritten(renders)
        XCTAssertEqual([counts.form, counts.title, counts.progress], [1, 2, 2])

        for (round, title) in ["Hythe", "Hove"].enumerated() {
            model.title = title
            await settle()
            XCTAssertEqual(held(ties.field, as: String.self), title, "the model's own write reached the field")
            rendersWhatWasWritten(renders)
            XCTAssertEqual(
                [counts.form, counts.title, counts.progress], [1, 3 + round, 2],
                "the title's readers alone, write \(round + 1)")
        }

        model.progress = 0.9
        await settle()
        XCTAssertEqual(standing(ties.slider)?.destination, 0.9, "the slider is sent where the model's progress is")
        XCTAssertEqual(standing(ties.slider)?.value, 0.4, "as a program's write: it travels there")
        rendersWhatWasWritten(renders)
        XCTAssertEqual([counts.form, counts.title, counts.progress], [1, 4, 3])
    }

    /// SEVERAL WRITES OF ONE TURN ARRIVE AS THE LAST, and a conversion read straight after a write - before any
    /// turn - is worked out from it; the turn that follows publishes nothing again.
    func testAModelsWriteIsReadAtOnceAndPublishedOnce() async throws {
        let player = State(Player(progress: 0.2))
        let held = Holding()
        let model = player.wrappedValue
        var worked = 0
        let percent = DerivationScope.collect(into: &held.sources) {
            player.projectedValue.progress.convert { worked += 1; return $0 * 100 }
        }
        XCTAssertEqual(percent.wrappedValue, 20)
        let source = player.projectedValue.progress.storage
        let before = worked

        model.progress = 0.3
        model.progress = 0.5
        XCTAssertEqual(percent.wrappedValue, 50, "read in the same handler, it is worked out from the write")
        let revision = source.targetRevision

        await settle()
        XCTAssertEqual(source.targetRevision, revision, "the turn after publishes nothing again")
        XCTAssertEqual(percent.wrappedValue, 50)
        XCTAssertEqual(worked, before + 1, "worked out once for the two writes")

        model.progress = 0.7
        await settle()
        XCTAssertEqual(source.value, 0.7, "and the model is heard again")
    }

    // MARK: - What a setter does

    /// A SETTER THAT ROUNDS IS HEARD: handed 0.56 by the program or by the user, the model keeps 0.6 - and 0.6 is
    /// where the field's source is sent, the setter run once each time.
    func testASetterThatRoundsIsWhereTheFieldStands() throws {
        let (player, renders) = (State(Player()), Renders())
        let ties = try form(over: player, Counts(), renders)
        let model = player.wrappedValue
        model.rounds = true

        player.projectedValue.progress.wrappedValue = 0.56
        XCTAssertEqual(model.progress, 0.6)
        XCTAssertEqual(standing(ties.slider)?.destination, 0.6, "the program's write: the model's value, not its own")
        XCTAssertEqual(model.writes.progress, 1)

        // The host reads this side's write, as its frame does, before the user takes the thumb: a report speaks
        // of the lanes the host last read.
        Renderer.shared.board.cycle(now: 0, reducesMotion: false)
        _ = Renderer.shared.board.dirty()
        dragged(ties.slider, to: 0.32)
        XCTAssertEqual(model.progress, 0.3)
        XCTAssertEqual(standing(ties.slider)?.destination, 0.3, "the user's report: where the model put it")
        XCTAssertEqual(model.writes.progress, 2, "the setter ran once for the report")
    }

    /// A SETTER THAT CHANGES ANOTHER PROPERTY TELLS THAT PROPERTY'S RECEIVERS TOO: a title typed that turns the
    /// volume down sends the slider on the volume there.
    func testASetterThatWritesAnotherPropertyReachesItsReceivers() async throws {
        let (player, renders) = (State(Player()), Renders())
        let model = player.wrappedValue
        model.mutes = true
        let patch = renders.render(VStack {
            TextField(player.projectedValue.title).id("field")
            Slider(player.projectedValue.volume).id("volume")
        }.node)
        let field = try XCTUnwrap(find("field", in: patch)?.driven?.attachments[.text]?.state)
        let volume = try XCTUnwrap(find("volume", in: patch)?.driven?.attachments[.value]?.state)

        typed(field, "Hull")
        XCTAssertEqual(model.volume, 0)
        await settle()
        XCTAssertEqual(standing(volume)?.destination, 0, "the volume's own receiver heard its change")
    }

    /// A WAY BACK INTO A MODEL'S PROPERTY IS REFUSED BEFORE ITS SETTER RUNS: an object has no record to be asked
    /// about beforehand. The conversion still follows the property, and the property is edited through its own
    /// binding.
    func testAWayBackIntoAModelsPropertyIsRefusedUnwritten() {
        let player = State(Player(progress: 0.2))
        let held = Holding()
        let model = player.wrappedValue
        let percent = DerivationScope.collect(into: &held.sources) {
            player.projectedValue.progress.convert({ $0 * 100 }, back: { $0 / 100 })
        }

        percent.wrappedValue = 80
        XCTAssertEqual(model.progress, 0.2)
        XCTAssertEqual(model.writes.progress, 0, "refused before the setter ran")
        XCTAssertTrue(hasComplained("a way back into a property of an object"))

        player.projectedValue.progress.wrappedValue = 0.8
        XCTAssertEqual(percent.wrappedValue, 80, "the conversion follows the property all the same")
    }

    // MARK: - Another model

    /// THE STATE COMES TO HOLD ANOTHER MODEL: a binding made before edits the new one, the controls stand where
    /// the new one does at once - where both held the same value too - and nothing the old model says or takes
    /// afterwards reaches the new.
    func testAnotherModelIsEditedAndTheOldOneSaysNothing() async throws {
        let (player, counts, renders) = (State(Player(title: "same", progress: 0.2)), Counts(), Renders())
        let ties = try form(over: player, counts, renders)
        let title = player.projectedValue.title
        let (old, new) = (player.wrappedValue, Player(title: "same", progress: 0.8))

        // A movement begun on the old model's progress.
        old.progress = 0.6
        await settle()
        XCTAssertEqual(standing(ties.slider)?.value, 0.2, "traveling")

        player.wrappedValue = new
        XCTAssertEqual(standing(ties.slider)?.destination, 0.8)
        XCTAssertEqual(standing(ties.slider)?.value, 0.8, "the new model's progress, at once and still")
        XCTAssertEqual(held(ties.field, as: String.self), "same")

        title.wrappedValue = "typed"
        XCTAssertEqual(new.title, "typed", "the binding made before edits the model the state holds now")
        XCTAssertEqual(old.title, "same")

        let writes = new.writes
        old.title = "late"
        old.progress = 0.1
        await settle()
        XCTAssertEqual(held(ties.field, as: String.self), "typed", "the old model's word changes nothing")
        XCTAssertEqual(standing(ties.slider)?.destination, 0.8)
        XCTAssertEqual([new.writes.title, new.writes.progress], [writes.title, writes.progress])

        new.title = "heard"
        await settle()
        XCTAssertEqual(held(ties.field, as: String.self), "heard", "and the new model is heard")
    }

    /// A MOVEMENT OF A MODEL'S FIELD TRAVELS UNDER THE MOTION IT WAS SENT WITH, and its setter runs once: the field
    /// is not put back where the model still stood between the destination laid and the model told.
    func testAMovementOfAModelsFieldKeepsItsOwnMotion() throws {
        let (player, renders) = (State(Player(progress: 0.2)), Renders())
        let ties = try form(over: player, Counts(), renders)
        let sent = MotionLaw.eased(.milliseconds(300), curve: .linear)

        let run = try XCTUnwrap(player.projectedValue.progress.motionChannel).move(to: 0.6, sent)

        XCTAssertNil(run.resultSoFar)
        XCTAssertEqual(standing(ties.slider)?.law, sent, "the movement's own motion was laid over")
        XCTAssertEqual(standing(ties.slider)?.destination, 0.6)
        XCTAssertEqual(player.wrappedValue.writes.progress, 1)
    }

    /// ANOTHER MODEL ENDS THE OLD ONE'S MOVEMENT AS DETACHED - where the new model stands exactly where the old
    /// one was going, too: nothing of the value differs, only whose it is.
    func testAnotherModelEndsTheOldOnesMovementDetached() throws {
        let (player, renders) = (State(Player(progress: 0.2)), Renders())
        let ties = try form(over: player, Counts(), renders)

        let run = try XCTUnwrap(player.projectedValue.progress.motionChannel).move(to: 0.6, .eased(.milliseconds(300)))
        XCTAssertNil(run.resultSoFar, "the old model's progress travels")
        XCTAssertEqual(standing(ties.slider)?.value, 0.2)

        player.wrappedValue = Player(progress: 0.6)
        XCTAssertEqual(run.resultSoFar, .detached, "the movement was the old model's")
        XCTAssertEqual(standing(ties.slider)?.value, 0.6, "the new model's progress, at once")
        XCTAssertEqual(standing(ties.slider)?.velocity, [0])
    }

    /// A SETTER THAT PUTS ANOTHER MODEL IN ITS OWN PLACE: what was written to the old model ends detached and the
    /// new one keeps what it held, its setter never run - by a movement, and by the user's report.
    func testASetterThatSwapsItsModelLeavesTheNewOneUnwritten() throws {
        let (player, renders) = (State(Player(progress: 0.2)), Renders())
        let ties = try form(over: player, Counts(), renders)
        let (first, second, third) = (player.wrappedValue, Player(progress: 0.9), Player(progress: 0.5))
        first.afterProgress = { player.wrappedValue = second }
        second.afterProgress = { player.wrappedValue = third }

        let run = try XCTUnwrap(player.projectedValue.progress.motionChannel).move(to: 0.6, .eased(.milliseconds(300)))
        XCTAssertEqual(run.resultSoFar, .detached, "taken for the first model, which is gone")
        XCTAssertEqual(first.progress, 0.6, "the first model took its write")
        XCTAssertEqual([second.progress, Double(second.writes.progress)], [0.9, 0], "the second kept its own")
        XCTAssertEqual(standing(ties.slider)?.value, 0.9, "and the slider stands where the second does")

        // The host's cycle: it reads this side's writes and hears that the value is another model's.
        _ = Renderer.shared.hostCycle(now: 0, reducesMotion: false)
        dragged(ties.slider, to: 0.3)
        XCTAssertEqual(second.progress, 0.3, "the user's report reached the model it was made on")
        XCTAssertEqual([third.progress, Double(third.writes.progress)], [0.5, 0], "the third kept its own")
        XCTAssertEqual(standing(ties.slider)?.destination, 0.5, "and the slider stands where the third does")
    }

    /// A MODEL WRITTEN OFF THE UI THREAD IS SAID: its word comes before the write is done, on the writer's thread,
    /// so the read that follows may come too early. It is read all the same, by the UI thread's job - here held
    /// back until the write is done, which is the one order a test can stand on.
    func testAModelWrittenOffTheUIThreadIsSaid() async throws {
        let loose = State(Loose())
        let held = Holding()
        let source = DerivationScope.collect(into: &held.sources) { loose.projectedValue.level.storage }
        let model = loose.wrappedValue
        // The executor takes the first thread that asks for the UI thread: this one, as at an application's start.
        XCTAssertEqual(UIThreadExecutor.shared.isIsolatingCurrentContext(), true)

        Self.whileTheUIThreadIsHeld { model.level = 0.7 }
        await settle()

        XCTAssertTrue(hasComplained("was written off the UI thread"))
        XCTAssertEqual(source.value, 0.7, "read all the same, the write being done by then")
    }

    /// Runs `write` on another thread and holds this one until it is done: the UI thread's jobs the write booked
    /// run after it. An `await` here would let the job read before the setter finished.
    private static func whileTheUIThreadIsHeld(_ write: @escaping @Sendable () -> Void) {
        let done = DispatchSemaphore(value: 0)
        Thread.detachNewThread {
            write()
            done.signal()
        }
        done.wait()
    }

    /// WHAT THE HOST SAYS BEFORE IT HEARD OF THE NEW MODEL IS THE OLD ONE'S: a report made between the swap and
    /// the cycle that tells the host is refused - the two models holding the same, too - and once the host was
    /// told, the control's report is the user's on the model it shows.
    func testAReportMadeBeforeTheHostHeardOfTheNewModelIsRefused() throws {
        let (player, renders) = (State(Player(title: "same")), Renders())
        let ties = try form(over: player, Counts(), renders)
        let image = try XCTUnwrap(Renderer.shared.storage(of: ties.field))
        let field = HostStateAttachment(
            state: ties.field, direction: .inOut, door: try XCTUnwrap(image.door), laneKind: image.laneKind)
        let new = Player(title: "same")

        player.wrappedValue = new
        XCTAssertFalse(
            HostBoundary.report(.string("late"), through: field, origin: .user),
            "said of the old model: the host has not heard of the new one")
        XCTAssertEqual([new.title, String(new.writes.title)], ["same", "0"])

        _ = Renderer.shared.hostCycle(now: 0, reducesMotion: false)
        XCTAssertTrue(HostBoundary.report(.string("typed"), through: field, origin: .user))
        XCTAssertEqual(new.title, "typed", "told of the new model, the control's report is the user's on it")
    }

    // MARK: - Who hears, and for how long

    /// NOTHING IS ARMED WITH NOBODY TO HEAR, AND ONE HEARING SERVES A MODEL'S PROPERTY however often its views
    /// come and go: a write and a read through the binding arm nothing; the form shown, hidden and shown again
    /// with no write between arms each property once.
    func testAHearingIsArmedOnceForAModelsPropertyAndOnlyWhenWanted() throws {
        let (player, counts, renders) = (State(Player()), Counts(), Renders())
        let binding = player.projectedValue
        var armed = ObjectHearing.armed

        binding.title.wrappedValue = "written"
        XCTAssertEqual(binding.title.wrappedValue, "written")
        XCTAssertEqual(ObjectHearing.armed, armed, "a read and a write need no hearing")

        func tree(_ shown: Bool) -> Node { PlayerEditor(player: binding, counts: counts, shown: shown).node }

        renders.render(tree(true))
        XCTAssertEqual(ObjectHearing.armed, armed + 2, "the title and the progress, each once")
        armed = ObjectHearing.armed

        for _ in 0..<3 {
            renders.render(tree(false))
            renders.render(tree(true))
        }
        XCTAssertEqual(ObjectHearing.armed, armed, "no write between: the hearing armed first still stands")
    }

    /// A HEARING KEEPS NOTHING ALIVE: its views gone, a model's write reaches nobody and arms nothing, and the
    /// model is freed with its owner though a hearing was armed on it.
    func testAHearingNobodyWaitsForExpiresAndHoldsNoModel() async throws {
        weak var model: Player?
        let counts = Counts()

        do {
            // The tree holds the view, the view the binding, the binding the model: all of it ends here.
            let renders = Renders()
            let player = State(Player())
            model = player.wrappedValue
            let binding = player.projectedValue

            func tree(_ shown: Bool) -> Node { PlayerEditor(player: binding, counts: counts, shown: shown).node }

            renders.render(tree(true))
            renders.render(tree(false))
            renders.render(tree(false))
            XCTAssertEqual(player.storage.parts.count, 0, "nothing of the model is shown")

            let armed = ObjectHearing.armed
            player.wrappedValue.title = "unheard"
            await settle()
            XCTAssertEqual(ObjectHearing.armed, armed, "said to nobody: nothing is armed again")
            XCTAssertFalse(Renderer.shared.needsRender)
        }

        XCTAssertNil(model, "the model went with its owner")
    }
}

/// What a test holds as an element would: the sources a build made or found.
private final class Holding {
    var sources: [AnyObject] = []
}
