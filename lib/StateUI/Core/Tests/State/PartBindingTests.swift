// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// One binding for a state, a property of it and a position in it: a control edits one field of a record, a reader
// of a field hears that field alone, and every road a value comes in by ends at the owner's one record.

import XCTest
@_spi(Host) @testable import StateUI

/// A plain record: no protocol of the library's, and nothing that compares it.
private struct Draft: Sendable {
    var title = ""
    var progress = 0.0
    var address = Address()
}

private struct Address: Equatable, Sendable {
    var city = "Gdynia"
    var zip = "81-000"
}

/// How many times each closure of a form was built.
private final class Counts {
    var form = 0
    var title = 0
    var progress = 0
    var both = 0
    var record = 0
}

/// A form over two fields, which hands both on and reads neither.
private struct EditorFields: View {
    @Binding var title: String
    @Binding var progress: Double
    let counts: Counts

    var body: some View {
        counts.form += 1
        return VStack {
            TextField($title).id("field")
            Slider($progress).id("slider")
            Rectangle().opacity($progress).id("bar")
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

private struct BothReader: View {
    @Binding var title: String
    @Binding var progress: Double
    let counts: Counts

    var body: some View {
        counts.both += 1
        return Text("\(title) \(progress)").id("both")
    }
}

/// A reader of the whole record, as `draft.title` read off a `@State` is.
private struct RecordReader: View {
    @Binding var draft: Draft
    let counts: Counts

    var body: some View {
        counts.record += 1
        return Text(draft.title).id("record")
    }
}

/// The form and its readers over one record somebody else owns.
private struct DraftEditor: View {
    @Binding var draft: Draft
    let counts: Counts

    var body: some View {
        VStack {
            EditorFields(title: $draft.title, progress: $draft.progress, counts: counts)
            TitleReader(title: $draft.title, counts: counts)
            ProgressReader(progress: $draft.progress, counts: counts)
            BothReader(title: $draft.title, progress: $draft.progress, counts: counts)
            RecordReader(draft: $draft, counts: counts)
        }
    }
}

/// A view that makes its own record in its initializer and keeps a field's binding there too.
private struct EarlyField: View {
    @State var owner: Draft
    let progress: Binding<Double>
    let percent: Binding<Double>
    let revision: Int

    init(seed: Double, revision: Int) {
        let state = State(Draft(progress: seed))
        _owner = state
        progress = state.projectedValue.progress
        percent = state.projectedValue.progress.convert({ $0 * 100 }, back: { $0 / 100 })
        self.revision = revision
    }

    var body: some View {
        VStack {
            Slider(progress).id("slider")
            Slider(percent).maximum(100).id("percent")
        }
    }
}

/// A view that offers a choice of one field of a record, or nothing of it.
private struct Choosing: View {
    @Binding var draft: Draft
    let picking: Bool

    var body: some View {
        VStack {
            if picking {
                Picker(["small", "large"], selection: $draft.title)
            } else {
                Text("nothing of the record")
            }
        }
    }
}

/// A row of a list, with a field a control edits.
private struct Chore: Sendable {
    let id: Int
    var done = false
}

/// A list whose every row is a control on that row's position - built all at once, or as its list asks.
private struct ChoreList: View {
    @Binding var chores: [Chore]
    let asked: Bool

    var body: some View {
        // Each row stands where its number says.
        let places = Dictionary(uniqueKeysWithValues: chores.enumerated().map { ($1.id, $0) })

        return VStack {
            if asked {
                ItemsView(chores, id: \.id) { chore in Toggle($chores[places[chore.id] ?? 0].done).kind(.checkbox) }
            } else {
                ForEach(chores, id: \.id) { chore in Toggle($chores[places[chore.id] ?? 0].done).kind(.checkbox) }
            }
        }
    }
}

/// A span whose two ends one control moves together.
private struct Span: Sendable {
    var low = 0.0
    var high = 1.0
    var note = ""
}

/// A record whose fields share their names with a binding's own members.
private struct Feed: Sendable {
    var post = ""
    var convert = 0
}

/// An object with a property nothing says the changes of.
private final class Plain {
    var name = "plain"
}

@MainActor
final class PartBindingTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearStates()
        Renderer.shared.clearInvalidation()
    }

    /// The element `id` anywhere in a patch.
    private func find(_ id: String, in patch: HostPatch) -> HostPatch? {
        if patch.id == .named(id) { return patch }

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

    /// The form over `draft`, rendered, with the numbers its three controls are tied by.
    private func form(
        over draft: State<Draft>, _ counts: Counts, _ renders: Renders
    ) throws -> (field: Int32, slider: Int32, bar: Int32) {
        let patch = renders.render(DraftEditor(draft: draft.projectedValue, counts: counts).node)

        return (
            try XCTUnwrap(find("field", in: patch)?.driven?.attachments[.text]?.state),
            try XCTUnwrap(find("slider", in: patch)?.driven?.attachments[.value]?.state),
            try XCTUnwrap(find("bar", in: patch)?.driven?.attachments[.opacity]?.state))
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

    /// Where the number on `lane` of the point carried under `number` stands, and where it is headed.
    private func standing(_ number: Int32, lane: WritableKeyPath<Point, Double>) -> (value: Double, destination: Double)? {
        guard let image = Renderer.shared.storage(of: number), let whole = ChannelLanes<Point>(
            carried: Renderer.shared.board.read(image, lanes: ChannelLanes<Point>.lanes))
        else { return nil }

        return (whole.value[keyPath: lane], whole.destination[keyPath: lane])
    }

    /// Where the channel of the state carried under `number` is headed.
    private func destination(_ number: Int32) -> Double? {
        standing(number)?.destination
    }

    /// A rectangle the platform measures and a scroller the user slides, each with a slider on one field of its
    /// state: the numbers the four are tied by.
    private func carriedOwners(
        _ room: State<Rect>, _ offset: State<Point>, _ renders: Renders
    ) throws -> (measured: Int32, width: Int32, scroller: Int32, y: Int32) {
        let patch = renders.render(VStack {
            Caliper().measured(into: room.projectedValue).id("measured")
            Slider(room.projectedValue.width).maximum(400).id("width")
            ScrollView { Text("long") }.scrollOffset(offset.projectedValue).id("scroller")
            Slider(offset.projectedValue.y).maximum(400).id("y")
        }.node)

        return (
            try XCTUnwrap(find("measured", in: patch)?.driven?.attachments[CaliperContract.measured.token]?.state),
            try XCTUnwrap(find("width", in: patch)?.driven?.attachments[.value]?.state),
            try XCTUnwrap(find("scroller", in: patch)?.driven?.attachments[.scrollOffset]?.state),
            try XCTUnwrap(find("y", in: patch)?.driven?.attachments[.value]?.state))
    }

    // MARK: - A form over one record

    /// A FIELD AND A SLIDER EDIT TWO FIELDS OF ONE RECORD: each report lands in its own field and keeps the other,
    /// and the slider and the bar, handed one field, are tied to one state.
    func testAFormEditsTwoFieldsOfOneRecord() throws {
        let (draft, renders) = (State(Draft()), Renders())
        let ties = try form(over: draft, Counts(), renders)

        XCTAssertEqual(ties.slider, ties.bar, "one field handed to two controls is one state")

        typed(ties.field, "Hull")
        dragged(ties.slider, to: 0.4)

        XCTAssertEqual(draft.wrappedValue.title, "Hull", "the field's report reached the record")
        XCTAssertEqual(draft.wrappedValue.progress, 0.4, "and the slider's kept it")
        XCTAssertEqual(draft.wrappedValue.address, Address(), "what neither edits stands")
    }

    /// WHO IS BUILT AGAIN: a field's report wakes the readers of that field and of the whole record - never a
    /// reader of another field, never a view that only hands bindings on.
    func testAFieldsWriteWakesItsReadersAndTheRecordsAlone() throws {
        let (draft, counts, renders) = (State(Draft()), Counts(), Renders())
        let ties = try form(over: draft, counts, renders)
        let built = [counts.form, counts.title, counts.progress, counts.both, counts.record]
        XCTAssertEqual(built, [1, 1, 1, 1, 1])

        typed(ties.field, "Hull")
        rendersWhatWasWritten(renders)
        XCTAssertEqual(
            [counts.form, counts.title, counts.progress, counts.both, counts.record], [1, 2, 1, 2, 2],
            "the title moved: its readers and the record's, nobody else")

        dragged(ties.slider, to: 0.4)
        rendersWhatWasWritten(renders)
        XCTAssertEqual(
            [counts.form, counts.title, counts.progress, counts.both, counts.record], [1, 2, 2, 3, 3],
            "the progress moved: its readers and the record's, nobody else")
    }

    /// A RESET OF THE WHOLE RECORD, written with no field's binding, reaches both controls and wakes the readers
    /// of each field that changed.
    func testAResetOfTheRecordReachesEveryField() throws {
        let (draft, counts, renders) = (State(Draft(title: "Hull", progress: 0.4)), Counts(), Renders())
        let ties = try form(over: draft, counts, renders)

        draft.wrappedValue = Draft(title: "", progress: 0.4)
        XCTAssertEqual(held(ties.field, as: String.self), "", "the field shows the record's title")
        rendersWhatWasWritten(renders)
        XCTAssertEqual([counts.title, counts.progress], [2, 1], "the progress did not change: its reader rests")

        draft.wrappedValue = Draft()
        XCTAssertEqual(destination(ties.slider), 0, "the slider is sent where the record's progress is")
        rendersWhatWasWritten(renders)
        XCTAssertEqual([counts.title, counts.progress], [2, 2])
    }

    /// THE OWNER'S WORD IS ON THE WHOLE RECORD: a report its validator refuses leaves the record as it stood and
    /// puts the control back, and one it takes is kept once.
    func testTheOwnerIsAskedAboutTheRecordAndKeepsItOnce() throws {
        let (draft, renders) = (State(Draft(title: "Hull")), Renders())
        var asked: [Draft] = []
        var kept = 0
        draft.storage.refuses = { record in
            asked.append(record)
            return record.title.count > 5 ? "a title is five letters at most" : nil
        }
        draft.storage.keep = { _ in kept += 1 }
        let ties = try form(over: draft, Counts(), renders)

        typed(ties.field, "Kingston")
        XCTAssertEqual(asked.last?.title, "Kingston", "the validator saw the record with the title proposed")
        XCTAssertEqual(draft.wrappedValue.title, "Hull", "a record refused is not written")
        XCTAssertEqual(held(ties.field, as: String.self), "Hull", "and the control stands where the record does")
        XCTAssertEqual(kept, 0)

        typed(ties.field, "Hythe")
        XCTAssertEqual(draft.wrappedValue.title, "Hythe")
        XCTAssertEqual(kept, 1, "one report, one record kept")
    }

    // MARK: - A field's own writes

    /// A WRITE NAMED THROUGH A FIELD IS THAT FIELD'S, equal or not - what follows it wakes - and a write of its
    /// neighbor, or of the record with the field unchanged, is none.
    func testAWriteNamedThroughAFieldIsItsOwnAndANeighborsIsNot() throws {
        let (draft, renders) = (State(Draft(progress: 0.4)), Renders())
        let progress = draft.projectedValue.progress
        _ = try form(over: draft, Counts(), renders)
        let source = progress.storage
        var stamp = source.stamp

        progress.wrappedValue = 0.4
        XCTAssertGreaterThan(source.stamp, stamp, "an equal write through the field is still its write")
        stamp = source.stamp

        draft.projectedValue.title.wrappedValue = "Hull"
        draft.wrappedValue = Draft(title: "Hythe", progress: 0.4)
        XCTAssertEqual(source.stamp, stamp, "a neighbor's write, and the record's with the field as it was")

        draft.wrappedValue.progress = 0.6
        XCTAssertGreaterThan(source.stamp, stamp, "the record written with the field changed is the field's write")
        XCTAssertEqual(source.reports, 0, "and none of them is a report of the host's")
    }

    /// TWO SPELLINGS OF ONE FIELD ARE ONE SOURCE: step by step or by one key path, from the owner or from a field
    /// of it handed on - and another field is another.
    func testEverySpellingOfAFieldMeetsOneSource() {
        let draft = State(Draft())
        let (binding, held) = (draft.projectedValue, Holding())

        DerivationScope.collect(into: &held.sources) {
            let stepped = binding.address.city.storage
            XCTAssertTrue(stepped === binding[dynamicMember: \.address.city].storage)
            XCTAssertTrue(stepped === draft.projectedValue.address.city.storage, "a second binding of the owner's")
            XCTAssertFalse(stepped === binding.address.zip.storage)
        }
    }

    /// A BINDING'S OWN MEMBERS COME FIRST: a field named `post` or `convert` is reached by its key path, and
    /// `$feed.post` is the binding's own `post(_:)`.
    func testAFieldNamedAsABindingsMemberIsReachedByItsKeyPath() {
        let feed = State(Feed())
        let binding = feed.projectedValue
        let posts: (Feed) -> Void = binding.post

        binding[dynamicMember: \.post].wrappedValue = "news"
        binding[dynamicMember: \.convert].wrappedValue = 3
        XCTAssertEqual(feed.wrappedValue.post, "news")
        XCTAssertEqual(feed.wrappedValue.convert, 3)
        _ = posts
    }

    // MARK: - Adoption

    /// A FIELD'S BINDING MADE BEFORE ITS RECORD WAS ADOPTED LENDS THE ADOPTED RECORD'S FIELD: on the number the
    /// first build issued, a report reaching the owner, and a conversion made of it then following the owner too.
    func testAFieldMadeBeforeAdoptionLendsTheAdoptedRecord() throws {
        let renders = Renders()
        let first = renders.render(EarlyField(seed: 0.2, revision: 0).node)
        let original = try XCTUnwrap(find("slider", in: first)?.driven?.attachments[.value]?.state)
        let percent = try XCTUnwrap(find("percent", in: first)?.driven?.attachments[.value]?.state)

        let fresh = EarlyField(seed: 0.9, revision: 1)
        let next = renders.render(fresh.node)
        // A tie that stands crosses as nothing; one sent again names its state.
        let carried = find("slider", in: next)?.driven?.attachments[.value]?.state ?? original

        XCTAssertEqual(fresh.owner.progress, 0.2, "the record adopted")
        XCTAssertEqual(carried, original, "the field's binding carries the adopted record's field, on its number")

        dragged(carried, to: 0.4)
        XCTAssertEqual(fresh.owner.progress, 0.4, "the control's report reached the owner")

        dragged(find("percent", in: next)?.driven?.attachments[.value]?.state ?? percent, to: 60)
        XCTAssertEqual(fresh.owner.progress, 0.6, "the conversion's way back reached it too")
    }

    // MARK: - Conversions

    /// A CONVERSION OF A FIELD FOLLOWS THAT FIELD: worked out again when it moves, not when its neighbor does, and
    /// a write into the result lands in the field with the rest of the record standing.
    func testAConversionOfAFieldFollowsItAloneAndWritesItBack() {
        let draft = State(Draft(title: "Hull", progress: 0.2))
        let held = Holding()
        var worked = 0

        let percent = DerivationScope.collect(into: &held.sources) {
            draft.projectedValue.progress.convert({ worked += 1; return $0 * 100 }, back: { $0 / 100 })
        }
        XCTAssertEqual(percent.wrappedValue, 20)
        let before = worked

        draft.wrappedValue.title = "Hythe"
        XCTAssertEqual(percent.wrappedValue, 20)
        XCTAssertEqual(worked, before, "the title is no source of the percent")

        draft.wrappedValue.progress = 0.5
        XCTAssertEqual(percent.wrappedValue, 50, "read straight after the write, it is worked out from it")

        percent.wrappedValue = 80
        XCTAssertEqual(draft.wrappedValue.progress, 0.8)
        XCTAssertEqual(draft.wrappedValue.title, "Hythe", "the way back wrote the field and kept the record")
    }

    /// A WAY BACK INTO TWO FIELDS OF ONE RECORD writes the record once: both fields in one value, asked of the
    /// owner's validator once and kept once - or, refused, neither.
    func testAWayBackIntoTwoFieldsWritesTheRecordOnce() {
        let span = State(Span())
        let held = Holding()
        var asked: [Span] = []
        var kept: [Span] = []
        span.storage.refuses = { record in
            asked.append(record)
            return record.low > record.high ? "a span runs upwards" : nil
        }
        span.storage.keep = { kept.append($0) }

        let width = DerivationScope.collect(into: &held.sources) {
            Binding<Double>.multi(span.projectedValue.low, span.projectedValue.high)
                .convert({ $1 - $0 }) { width in (0.25, 0.25 + width) }
        }
        XCTAssertEqual(width.wrappedValue, 1)

        width.wrappedValue = 0.5
        XCTAssertEqual([span.wrappedValue.low, span.wrappedValue.high], [0.25, 0.75])
        XCTAssertEqual(kept.count, 1, "two fields, one record written")
        XCTAssertEqual(kept.last?.high, 0.75)
        XCTAssertTrue(asked.contains { $0.low == 0.25 && $0.high == 0.75 }, "the validator saw both fields at once")

        width.wrappedValue = -1
        XCTAssertEqual([span.wrappedValue.low, span.wrappedValue.high], [0.25, 0.75], "refused whole: neither field")
        XCTAssertEqual(kept.count, 1)
        XCTAssertEqual(
            [span.projectedValue.low.storage.value, span.projectedValue.high.storage.value], [0.25, 0.75],
            "and each field's source stands where the record does")
        XCTAssertEqual(width.wrappedValue, 0.5, "as the result does")
    }

    // MARK: - A position

    /// A POSITION OF A LIST IS A BINDING: a control handed `$flags[1]` reports into that position, and a list
    /// that loses the position and has it again shows what stands there then.
    func testAPositionOfAListIsItsOwnState() throws {
        let flags = State([false, false, false])
        let renders = Renders()
        let patch = renders.render(VStack { Toggle(flags.projectedValue[1]).kind(.switch).id("second") }.node)
        let tie = try XCTUnwrap(find("second", in: patch)?.driven?.attachments[.isOn]?.state)

        moved(tie, to: 1)
        XCTAssertEqual(flags.wrappedValue, [false, true, false], "the switch wrote its own position")

        flags.wrappedValue = [true]
        XCTAssertEqual(held(tie, as: Bool.self), true, "a position gone leaves the control as it stood")
        moved(tie, to: 0)
        XCTAssertEqual(flags.wrappedValue, [true], "and takes no report")

        flags.wrappedValue = [true, false]
        XCTAssertEqual(held(tie, as: Bool.self), false, "the position back shows what stands there now")
    }

    // MARK: - Every road into the owner

    /// WHATEVER ROAD A RECORD COMES IN BY, EVERY FIELD WITH A SOURCE FOLLOWS: a write, a landing, a post, a field's
    /// own write, a value a store kept.
    func testEveryRoadIntoTheOwnerReachesItsFields() async {
        let draft = State(Draft())
        let binding = draft.projectedValue
        let held = Holding()
        let (title, progress) = DerivationScope.collect(into: &held.sources) {
            (binding.title.storage, binding.progress.storage)
        }

        func agrees(_ road: String) {
            XCTAssertEqual(title.value, draft.wrappedValue.title, road)
            XCTAssertEqual(progress.value, draft.wrappedValue.progress, road)
        }

        draft.wrappedValue = Draft(title: "a", progress: 0.1)
        agrees("the owner's write")

        binding.land(Draft(title: "b", progress: 0.2))
        agrees("a landing")

        binding.post(Draft(title: "c", progress: 0.3))
        binding.progress.post { $0 + 0.1 }
        await settle()
        XCTAssertEqual(draft.wrappedValue.progress, 0.4, accuracy: 1e-9)
        agrees("posts to the record and to a field")

        binding.title.wrappedValue = "d"
        agrees("a field's own write")

        progress.snap(0.9)
        XCTAssertEqual(draft.wrappedValue.progress, 0.9, "a value the field's source took reached the record")
        agrees("the source's landing")

        draft.storage.land(kept: Draft(title: "e", progress: 0.5))
        agrees("a kept value landing")
    }

    /// A FIELD OF A STATE THE HOST CARRIES is driven through the state: a slider on one side of a carried
    /// rectangle reports into the rectangle, whose own tie shows it.
    func testAFieldOfACarriedStateReportsIntoIt() throws {
        let room = State(Rect(x: 0, y: 0, width: 10, height: 20))
        let renders = Renders()
        let patch = renders.render(VStack {
            Caliper().measured(into: room.projectedValue).id("measured")
            Slider(room.projectedValue.width).maximum(100).id("slider")
        }.node)
        let tie = try XCTUnwrap(find("slider", in: patch)?.driven?.attachments[.value]?.state)

        dragged(tie, to: 90)
        XCTAssertEqual(room.wrappedValue, Rect(x: 0, y: 0, width: 90, height: 20), "the side alone moved")

        room.wrappedValue.width = 40
        XCTAssertEqual(destination(tie), 40, "and the rectangle's write sends the slider there")
    }

    /// A HOST'S REPORT ON THE OWNER REACHES ITS FIELDS, at once and still as the report is: a frame the platform
    /// measures into a rectangle is where the slider on its width stands, and an offset the user slid is where the
    /// slider on its `y` stands.
    func testAHostsReportOnTheOwnerReachesItsFields() throws {
        let (room, offset, renders) = (State(Rect(x: 0, y: 0, width: 10, height: 20)), State(Point(x: 0, y: 0)), Renders())
        let ties = try carriedOwners(room, offset, renders)

        moved(ties.measured, to: [0, 0, 300, 20])
        XCTAssertEqual(room.wrappedValue.width, 300)
        XCTAssertEqual(standing(ties.width)?.destination, 300, "the frame measured reached the slider on its width")
        XCTAssertEqual(standing(ties.width)?.value, 300, "landed, as a report is")

        slid(ties.scroller, to: Point(x: 0, y: 120))
        XCTAssertEqual(offset.wrappedValue.y, 120)
        XCTAssertEqual(ties.y, ties.scroller, "the slider wears the offset's own lane")
        XCTAssertEqual(standing(ties.y, lane: \.y)?.destination, 120, "the offset the user slid reached the slider on its y")
        XCTAssertEqual(standing(ties.y, lane: \.y)?.value, 120, "landed, as a report is")
    }

    /// A MOVEMENT OF THE OWNER AND A LANDING ON IT REACH ITS FIELDS: sent somewhere while a scroller shows it, the
    /// offset's `y` is sent there too, under its own motion; snapped, it stands there at once.
    func testAMoveAndASnapOfAShownOwnerReachItsFields() throws {
        let (room, offset, renders) = (State(Rect(x: 0, y: 0, width: 10, height: 20)), State(Point(x: 0, y: 0)), Renders())
        let ties = try carriedOwners(room, offset, renders)

        try XCTUnwrap(offset.projectedValue.motionChannel).move(to: Point(x: 0, y: 200), .eased(.milliseconds(300)))
        XCTAssertEqual(offset.wrappedValue.y, 200)
        XCTAssertEqual(standing(ties.y, lane: \.y)?.destination, 200, "the owner's movement sent its field there")
        XCTAssertEqual(standing(ties.y, lane: \.y)?.value, 0, "a destination: the field travels there")

        offset.projectedValue.land(Point(x: 0, y: 50))
        XCTAssertEqual(standing(ties.y, lane: \.y)?.destination, 50)
        XCTAssertEqual(standing(ties.y, lane: \.y)?.value, 50, "a landing: the field stands there at once")
    }

    // MARK: - Who holds a source

    /// A SOURCE LIVES WHILE WHAT USES IT STANDS, and holds nothing alive: the view gone, its fields' sources are
    /// gone, and the record's storage is freed with its owner.
    func testAFieldsSourceLeavesWithTheViewThatUsedIt() throws {
        weak var owner: State<Draft>.Storage?
        let renders = Renders()

        do {
            let draft = State(Draft())
            owner = draft.storage
            _ = try form(over: draft, Counts(), renders)
            XCTAssertEqual(draft.storage.parts.count, 2, "the title and the progress, each once")

            renders.render(VStack { Text("nothing of the record") }.node)
            XCTAssertEqual(draft.storage.parts.count, 0, "nothing uses a field: no source stands")
        }

        XCTAssertNil(owner, "the record's storage went with its owner")
    }

    /// A CHOICE ITS ELEMENT READS IS THAT ELEMENT'S: a picker handed one field of a record is asked again when that
    /// field changes and not when its neighbor does, and holds the field's source only while it stands.
    func testAPickerOnAFieldReadsThatFieldAloneAndHoldsItsSource() {
        let draft = State(Draft(title: "large"))
        let renders = Renders()

        func tree(_ picking: Bool) -> Node {
            Choosing(draft: draft.projectedValue, picking: picking).node
        }

        renders.render(tree(true))
        XCTAssertEqual(draft.storage.parts.count, 1, "the picker reads the title through its source")
        Renderer.shared.clearInvalidation()

        draft.wrappedValue.progress = 0.5
        XCTAssertTrue(Renderer.shared.pendingChanges.isEmpty, "the progress is nothing the picker reads")

        draft.wrappedValue.title = "small"
        XCTAssertEqual(Renderer.shared.pendingChanges.count, 1, "the title's write asks the picker")

        // What was written is held until the render after the one that took it.
        renders.render(tree(false), changed: Renderer.shared.pendingChanges)
        Renderer.shared.clearInvalidation()
        renders.render(tree(false))
        XCTAssertEqual(draft.storage.parts.count, 0, "the picker gone, its field's source is gone")
    }

    /// A LIST'S ROWS GONE LEAVE NO SOURCE BEHIND: forty rows built at once, each a control on its position, then
    /// one - what stood for the thirty-nine gone is gone with them.
    func testRowsGoneLeaveNoSourceBehind() {
        let chores = State((0..<40).map { Chore(id: $0) })
        let renders = Renders()

        func tree() -> Node { ChoreList(chores: chores.projectedValue, asked: false).node }

        renders.render(tree())
        XCTAssertEqual(chores.storage.parts.count, 40, "a source for each row's field")

        chores.wrappedValue = [Chore(id: 0)]
        // What was written is held until the render after the one that took it.
        renders.render(tree(), changed: Renderer.shared.pendingChanges)
        Renderer.shared.clearInvalidation()
        renders.render(tree())
        XCTAssertEqual(chores.storage.parts.count, 1)
    }

    /// A LIST THAT BUILDS ITS ROWS AS ITS CELLS ASK holds a source for each row a cell holds, and lets it go with
    /// the cell: ten cells, ten sources; two cells, two - of forty rows.
    func testACellLetGoLetsItsRowsSourceGo() throws {
        let chores = State((0..<40).map { Chore(id: $0) })
        let renders = Renders()
        let patch = renders.render(ChoreList(chores: chores.projectedValue, asked: true).node)
        let list = try XCTUnwrap(patch.subtree.first { $0.type == .itemsView }, "no list in the patch")
        let rows = try XCTUnwrap(list.properties[.items].flatMap(ItemsEntries.init(memberValue:)))
            .sections.flatMap(\.items)
        let realized = try XCTUnwrap(list.events?[.itemsReachChanged], "the list hears no itemsReachChanged")
        XCTAssertEqual(chores.storage.parts.count, 0, "no row is built before a cell holds it")

        /// What a host says its cells hold.
        func hold(_ count: Int) {
            renders.fire(realized, with: [.strings(Array(rows.prefix(count)))])
            renders.revisit(changed: Renderer.shared.pendingChanges)
            Renderer.shared.clearInvalidation()
            renders.revisit(changed: [])
        }

        hold(10)
        XCTAssertEqual(chores.storage.parts.count, 10, "a source for each row a cell holds")

        hold(2)
        XCTAssertEqual(chores.storage.parts.count, 2, "the cells let go took their rows' sources with them")
    }

    // MARK: - Through an object

    /// A PROPERTY OF AN OBJECT is read and written through the object, and posted to - but nothing says when it
    /// changes: a control handed it is said once, shows the value as built, and writes nothing back.
    func testAPropertyOfAnObjectIsShownAndNotWrittenBack() async throws {
        let model = State(Plain())
        let name = model.projectedValue.name
        let renders = Renders()

        name.wrappedValue = "written"
        XCTAssertEqual(model.wrappedValue.name, "written", "the write goes straight to the object")
        name.post("posted")
        await settle()
        XCTAssertEqual(model.wrappedValue.name, "posted")

        let patch = renders.render(VStack { TextField(name).id("field") }.node)
        let tie = try XCTUnwrap(find("field", in: patch)?.driven?.attachments[.text]?.state)
        XCTAssertTrue(hasComplained("reaches a property of an object"))
        XCTAssertEqual(held(tie, as: String.self), "posted", "the field shows the value as built")

        typed(tie, "typed")
        XCTAssertEqual(model.wrappedValue.name, "posted", "what the user typed is not written back")
    }

    /// A binding into a slice keeps its collection index when the leading element disappears.
    func testASliceBindingUsesTheCollectionsIndexSpace() {
        let rows = State(["unused", "first", "second", "third"][1...])
        let second = rows.projectedValue[2]
        XCTAssertEqual(second.wrappedValue, "second")

        rows.wrappedValue = rows.wrappedValue.dropFirst()
        second.wrappedValue = "edited"
        XCTAssertEqual(rows.wrappedValue.startIndex, 2)
        XCTAssertEqual(Array(rows.wrappedValue), ["edited", "third"])
        XCTAssertEqual(second.wrappedValue, "edited")

        rows.wrappedValue = rows.wrappedValue.dropFirst()
        XCTAssertEqual(second.wrappedValue, "edited")
        second.wrappedValue = "late"
        XCTAssertEqual(Array(rows.wrappedValue), ["third"])
    }

    /// A nil initial value is evaluated once and remains distinct from a value awaiting initialization.
    func testAnOptionalStateCachesItsNilInitialValue() {
        var calls = 0
        func initial() -> String? {
            calls += 1
            return calls == 1 ? nil : "initialized twice"
        }
        let state = State(initial())

        XCTAssertNil(state.wrappedValue)
        XCTAssertNil(state.projectedValue.wrappedValue)
        state.wrappedValue = "present"
        state.projectedValue.wrappedValue = nil
        XCTAssertNil(state.wrappedValue)
        XCTAssertEqual(calls, 1)
    }

    /// After a reader switches positions it follows the new element and ignores writes to the previous one.
    func testAnIndexedReaderChangesWhichWritesRebuildIt() {
        let rows = State(["first", "second"])
        let index = State(0)
        let seen = ReadValues()
        let renders = Renders()
        renders.render(IndexedReader(rows: rows.projectedValue, index: index.projectedValue, seen: seen).node)

        func revisit() {
            let changes = Renderer.shared.pendingChanges
            Renderer.shared.clearInvalidation()
            renders.revisit(changed: changes)
        }
        index.wrappedValue = 1
        revisit()
        rows.projectedValue[0].wrappedValue = "old position"
        revisit()
        rows.projectedValue[1].wrappedValue = "new position"
        revisit()
        XCTAssertEqual(seen.values, ["first", "second", "new position"])
    }
}

/// What a test holds as an element would: the sources a build made or found.
private final class Holding {
    var sources: [AnyObject] = []
}

private final class ReadValues {
    var values: [String] = []
}

private struct IndexedReader: View {
    @Binding var rows: [String]
    @Binding var index: Int
    let seen: ReadValues

    var body: some View {
        let value = $rows[index].wrappedValue
        seen.values.append(value)
        return Text(value)
    }
}
