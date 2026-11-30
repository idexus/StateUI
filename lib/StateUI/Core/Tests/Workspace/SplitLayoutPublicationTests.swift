// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
import XCTest

@MainActor
final class SplitLayoutPublicationTests: XCTestCase {
    private typealias F = SplitLayoutFixture

    func testTheBindingPublishesOnlyACommittedEdit() throws {
        let baseline = F.studio(), state = State(baseline)
        let binding = state.projectedValue
        var writes: [F.Layout] = []
        state.storage.keep = { writes.append($0) }
        let docs = baseline.groups(in: baseline.regions[0])[0]
        let tools = baseline.groups(in: baseline.regions[1])[0]
        let tab = try XCTUnwrap(baseline.selected(in: docs))

        XCTAssertFalse(try binding.editSplitLayout { try $0.move(.tab(tab), to: .group(docs, before: tab)) })
        XCTAssertThrowsError(try binding.editSplitLayout { next in
            _ = try next.open(.document(3), at: .edge(of: docs, .end))
            try next.move(.tab(tab), to: .group(tools))
        }) { XCTAssertEqual($0 as? SplitEditError, .incompatibleDomain) }
        XCTAssertEqual(writes, [])
        XCTAssertEqual(state.wrappedValue, baseline)

        var expected = baseline
        _ = try expected.open(.document(3), at: .edge(of: docs, .end))
        XCTAssertTrue(try binding.editSplitLayout { _ = try $0.open(.document(3), at: .edge(of: docs, .end)) })
        XCTAssertEqual(writes, [expected])
        XCTAssertEqual(state.wrappedValue, expected)
    }

    func testRenderedButtonsPublishOneAcceptedMoveAndNoRejectedOrUnchangedMove() throws {
        let initial = F.studio(), state = State(initial)
        let binding = state.projectedValue
        let docs = initial.groups(in: initial.regions[0])[0]
        let bottom = initial.groups(in: initial.regions[1])[0]
        let side = initial.groups(in: initial.regions[2])[0]
        let tab = try XCTUnwrap(initial.selected(in: bottom))
        var writes: [F.Layout] = []
        var errors: [SplitEditError] = []
        state.storage.keep = { writes.append($0) }
        func move(to target: SplitTarget) {
            do { try binding.editSplitLayout { try $0.move(.tab(tab), to: target) } }
            catch let reason as SplitEditError { errors.append(reason) }
            catch { XCTFail("Unexpected error: \(error)") }
        }
        let renders = Renders()
        let controls = renders.render(HStack {
            Button("Move to documents").id("reject").onClicked { move(to: .group(docs)) }
            Button("Keep in place").id("keep").onClicked { move(to: .group(bottom, before: tab)) }
            Button("Move to side").id("move").onClicked { move(to: .group(side)) }
        }.node)
        func click(_ id: String) throws {
            let callback = try XCTUnwrap(controls.child(id)?.events?[ClickElementContract.clicked.token])
            XCTAssertTrue(renders.fire(callback))
        }
        try click("reject")
        try click("keep")
        XCTAssertEqual(errors, [.incompatibleDomain])
        XCTAssertTrue(writes.isEmpty)
        XCTAssertEqual(state.wrappedValue, initial)
        try click("move")
        var expected = initial
        try expected.move(.tab(tab), to: .group(side))
        XCTAssertEqual(writes, [expected])
        XCTAssertEqual(state.wrappedValue, expected)
    }

    func testAUserEditOfALentLayoutPublishesTheOwningRecordOnce() throws {
        struct WindowState: Equatable {
            var layouts: [F.Layout]
            let title: String
        }
        let source = F.studio()
        let state = State(WindowState(layouts: [source, source], title: "Studio"))
        let binding = state.projectedValue.layouts[1]
        var written: [WindowState] = []
        state.storage.keep = { written.append($0) }
        let group = source.groups(in: source.regions[0])[0]
        let tab = try XCTUnwrap(source.selected(in: group))
        XCTAssertFalse(try binding.editSplitLayout(origin: .user) { try $0.move(.tab(tab), to: .group(group, before: tab)) })
        XCTAssertThrowsError(try binding.editSplitLayout(origin: .user) { _ = try $0.open(.tool(3), at: .group(group)) })
        XCTAssertTrue(written.isEmpty)

        var expected = source
        _ = try expected.split(group, toward: .end)
        XCTAssertTrue(try binding.editSplitLayout(origin: .user) { _ = try $0.split(group, toward: .end) })
        XCTAssertEqual(written, [WindowState(layouts: [source, expected], title: "Studio")])
        XCTAssertEqual(state.wrappedValue, written.first)
    }
}
