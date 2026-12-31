// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// The owner's record is the one truth of a part, by whichever road a value comes: a position lost and back, a
// post behind a change of the whole, a field of a conversion's result, a way back into two fields - and nothing a
// part's users let go of is kept.
// Design: docs/design/core/state.md#parts-of-a-state

import XCTest
@_spi(Host) @testable import StateUI

private struct Note: Sendable {
    var title = "old"
    var backup = ""
}

private struct Span: Sendable {
    var low = 0.0
    var high = 1.0
}

private struct Settings: Sendable {
    var volume = 0.5
}

private struct Mixer: Sendable {
    var settings = Settings()
    var progress = 0.0
}

private final class Tag {}

/// A row that keeps something a test can watch go.
private struct Row {
    var title = "row"
    let tag = Tag()
}

/// A view that makes its own record in its initializer and keeps a conversion of one field of it.
private struct EarlyPercent: View {
    @State var owner: Mixer
    let percent: Binding<Double>
    let revision: Int

    init(seed: Double, revision: Int) {
        let state = State(Mixer(progress: seed))
        _owner = state
        percent = state.projectedValue.progress.convert({ $0 * 100 }, back: { $0 / 100 })
        self.revision = revision
    }

    var ownerStorage: AnyObject { _owner.projectedValue.storage }

    var body: some View {
        Slider(percent).maximum(100).id("percent")
    }
}

/// What a test holds as an element would: the sources a build made or found.
private final class Holding {
    var sources: [AnyObject] = []
}

@MainActor
final class PartRecordTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearStates()
        Renderer.shared.clearInvalidation()
    }

    private func find(_ id: String, in patch: HostPatch) -> HostPatch? {
        if patch.id == .named(id) { return patch }

        return patch.children.lazy.compactMap { self.find(id, in: $0) }.first
    }

    /// The tie a host would be handed the text of the field `id` on.
    private func text(_ id: String, in patch: HostPatch) throws -> HostStateAttachment {
        let number = try XCTUnwrap(find(id, in: patch)?.driven?.attachments[.text]?.state)
        let image = try XCTUnwrap(Renderer.shared.storage(of: number))

        return HostStateAttachment(state: number, direction: .inOut, door: try XCTUnwrap(image.door), laneKind: image.laneKind)
    }

    /// What the host carries under `binding` as text.
    private func shown(_ attachment: HostStateAttachment) -> String? {
        HostBoundary.value(for: attachment).flatMap(String.init(carried:))
    }

    // MARK: - A position

    /// A POSITION ITS LIST HAS NOT TAKES NO REPORT, AND ONE THAT CAME BACK NONE OF THE ELEMENT BEFORE: the control
    /// is put back where it stood, said once, and until the host heard that the position holds another element
    /// its word is of the one before.
    func testAPositionLostAndBackTakesNoReportOfTheElementBefore() throws {
        let rows = State(["a", "b"])
        let renders = Renders()
        let field = try text(
            "field", in: renders.render(VStack { TextField(rows.projectedValue[1]).id("field") }.node))
        _ = Renderer.shared.hostCycle(now: 0, reducesMotion: false)

        rows.wrappedValue = ["a"]
        _ = HostBoundary.report(.string("typed"), through: field, origin: .user)
        XCTAssertEqual(rows.wrappedValue, ["a"])
        _ = Renderer.shared.hostCycle(now: 8, reducesMotion: false)
        XCTAssertEqual(shown(field), "b", "the control is put back where it stood")
        XCTAssertTrue(hasComplained("an element its collection no longer has"))

        rows.wrappedValue = ["a", "new"]
        XCTAssertFalse(
            HostBoundary.report(.string("late"), through: field, origin: .user), "said of the element before")
        XCTAssertEqual(rows.wrappedValue, ["a", "new"])

        let told = Renderer.shared.hostCycle(now: 16, reducesMotion: false).changes.first { $0.state == field.state }
        XCTAssertEqual(told?.renewed, true, "the host is told the position holds another")
        XCTAssertTrue(HostBoundary.report(.string("typed"), through: field, origin: .user))
        XCTAssertEqual(rows.wrappedValue, ["a", "typed"], "told, its report is the user's on what stands there")
        _ = renders
    }

    // MARK: - A post

    /// A VALUE POSTED TO A FIELD REPLACES NOTHING A CHANGE OF THE WHOLE IS OWED: the change posted between two
    /// values reads the first, and the second lands after it.
    func testAPostedValueReplacesNothingAChangeOfTheWholeReads() async {
        let note = State(Note())
        let binding = note.projectedValue

        binding.title.post("one")
        binding.post { var next = $0; next.backup = next.title; return next }
        binding.title.post("two")
        await settle()

        XCTAssertEqual([note.wrappedValue.title, note.wrappedValue.backup], ["two", "one"])
    }

    /// WITH NO CHANGE OF THE WHOLE BETWEEN, THE LAST VALUE POSTED STANDS and the ones before it are never written.
    func testOfValuesPostedToAFieldTheLastStands() async {
        let note = State(Note())
        var kept: [String] = []
        note.storage.keep = { kept.append($0.title) }

        note.projectedValue.title.post("one")
        note.projectedValue.title.post("two")
        await settle()

        XCTAssertEqual(kept, ["two"])
    }

    // MARK: - A conversion

    /// A FIELD OF A CONVERSION'S RESULT IS WRITTEN OVER ITS SOURCES AS THEY STAND: the result is worked out before
    /// the field is laid in it, so a source written a moment ago keeps what it was written.
    func testAFieldOfAResultIsLaidInItsSourcesAsTheyStand() {
        let point = State(Point(x: 0, y: 0))
        let held = Holding()
        let converted = DerivationScope.collect(into: &held.sources) {
            point.projectedValue.convert({ $0 }, back: { $0 })
        }
        XCTAssertEqual(converted.wrappedValue, Point(x: 0, y: 0))

        point.wrappedValue.y = 5
        converted.x.wrappedValue = 2

        XCTAssertEqual(point.wrappedValue, Point(x: 2, y: 5))
    }

    /// A WAY BACK INTO TWO FIELDS IS ASKED OF THE RECORD WITH BOTH LAID IN IT, never with one: a record its
    /// owner takes is not refused for what it would be half written.
    func testAWayBackIntoTwoFieldsIsAskedOfTheRecordWhole() {
        let span = State(Span())
        let held = Holding()
        var asked: [[Double]] = []
        span.storage.refuses = { record in
            asked.append([record.low, record.high])
            return record.low > record.high ? "a span runs upwards" : nil
        }

        let width = DerivationScope.collect(into: &held.sources) {
            Binding<Double>.multi(span.projectedValue.low, span.projectedValue.high)
                .convert({ $1 - $0 }) { width in (2.0, 2.0 + width) }
        }
        XCTAssertEqual(width.wrappedValue, 1)

        width.wrappedValue = 3
        XCTAssertEqual([span.wrappedValue.low, span.wrappedValue.high], [2, 5], "a valid record was refused")
        XCTAssertFalse(asked.contains([2, 1]), "the owner was asked about a record half written")

        width.wrappedValue = -1
        XCTAssertEqual([span.wrappedValue.low, span.wrappedValue.high], [2, 5], "one it refuses whole stays refused")
    }

    /// ONE FIELD IS ONE FIELD HOWEVER ITS ROAD IS WRITTEN - what a reading is weighed by against the state that
    /// moves what it reads.
    func testOneFieldIsOneFieldHoweverSpelled() {
        let mixer = State(Mixer())
        let binding = mixer.projectedValue

        XCTAssertEqual(binding.settings.volume.field, binding[dynamicMember: \.settings.volume].field)
        XCTAssertNotEqual(binding.settings.volume.field, binding.progress.field)
    }

    // MARK: - What is kept

    /// A ROW GONE IS FREED WITH ITS FIELD'S LAST USER: the owner's table keeps no source nobody holds, and so not
    /// the element its road reached last.
    func testARowGoneIsFreedWithItsFieldsLastUser() {
        let rows = State([Row()])
        weak var tag: Tag?
        tag = rows.wrappedValue[0].tag

        do {
            let held = Holding()
            let source = DerivationScope.collect(into: &held.sources) { rows.projectedValue[0].title.storage }
            XCTAssertEqual(source.value, "row")
            rows.wrappedValue = []
        }

        XCTAssertNil(tag, "the row is kept by a source nobody uses")
        XCTAssertEqual(rows.storage.parts.count, 0)
    }

    /// A FIELD'S CONVERSION KEPT PAST ITS VIEW KEEPS NO STATE: made before its record was adopted, it reaches the
    /// adopted record while that stands and holds nothing of it.
    func testAFieldsConversionKeptPastItsViewKeepsNoState() {
        weak var adopted: AnyObject?
        var kept: Binding<Double>?

        do {
            let renders = Renders()
            renders.render(EarlyPercent(seed: 0.2, revision: 0).node)
            let fresh = EarlyPercent(seed: 0.9, revision: 1)
            renders.render(fresh.node)
            adopted = fresh.ownerStorage
            kept = fresh.percent
            XCTAssertEqual(fresh.owner.progress, 0.2, "adopted")
            XCTAssertEqual(kept?.wrappedValue, 20, "and reached through the conversion")
            renders.render(Text("gone").node)
        }

        XCTAssertNil(adopted, "the conversion keeps the adopted state")
        _ = kept
    }

    /// A posted transform on a parent reads the child value posted before it through a different key-path spelling.
    func testAPostedParentTransformSeesTheEarlierChildAcrossKeyPathSpellings() async {
        let book = State(Book())
        let text = book.projectedValue.page.line.text
        let line = book.projectedValue[dynamicMember: \.page.line]

        text.post("first")
        line.post { line in
            var edited = line
            edited.copy = line.text
            return edited
        }
        text.post("last")
        await settle()

        XCTAssertEqual(book.wrappedValue.page.line.text, "last")
        XCTAssertEqual(book.wrappedValue.page.line.copy, "first")
    }
}

private struct Book: Sendable {
    var page = Page()

    struct Page: Sendable {
        var line = Line()
    }

    struct Line: Sendable {
        var text = "initial"
        var copy = ""
    }
}

