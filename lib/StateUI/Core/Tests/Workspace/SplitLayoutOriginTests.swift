// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
import XCTest

@MainActor
final class SplitLayoutOriginTests: XCTestCase {
    private typealias F = SplitLayoutFixture

    func testAUserEditLandsAtTheOwnerWhileAProgramEditWritesADestination() throws {
        struct Window {
            var layout: F.Layout {
                didSet { count = Double(layout.openTabs.count) }
            }
            var count: Double
        }
        let source = F.documents(.group([.document(1)]))
        let state = State(Window(layout: source, count: 1))
        let binding = state.projectedValue
        let group = source.groups(in: source.regions[0])[0]
        let renders = Renders()
        let patch = renders.render(Rectangle().width(binding.count).node)
        let number = try XCTUnwrap(patch.driven?[VisualElementContract.width.token]?.state)
        let image = try XCTUnwrap(Renderer.shared.storage(of: number))
        func channel() throws -> ChannelLanes<Double> {
            try XCTUnwrap(ChannelLanes<Double>(carried: Renderer.shared.board.read(image, lanes: ChannelLanes<Double>.lanes)))
        }
        XCTAssertTrue(try binding.layout.editSplitLayout { _ = try $0.open(.document(2), at: .group(group)) })
        XCTAssertEqual(try channel().destination, 2)
        XCTAssertEqual(try channel().value, 1)

        XCTAssertTrue(try binding.layout.editSplitLayout(origin: .user) { _ = try $0.open(.document(3), at: .group(group)) })
        XCTAssertEqual(try channel().destination, 3)
        XCTAssertEqual(try channel().value, 3)
        XCTAssertNil(binding.layout.standingSource?.image)
    }

    func testOwnerRefusalAndAVanishedSlotDoNotPublishAnEdit() throws {
        let source = F.documents(.group([.document(1)]))
        let state = State([source])
        let binding = state.projectedValue[0]
        let group = source.groups(in: source.regions[0])[0]
        var writes = 0
        state.storage.keep = { _ in writes += 1 }
        state.storage.refuses = { $0.first?.openTabs.count == 2 ? "At most one tab." : nil }
        XCTAssertFalse(try binding.editSplitLayout(origin: .user) { _ = try $0.open(.document(2), at: .group(group)) })
        XCTAssertEqual(writes, 0)
        XCTAssertEqual(state.wrappedValue, [source])

        state.wrappedValue = []
        XCTAssertFalse(binding.editSplitLayout(origin: .user) { _ in XCTFail("the slot is gone") })
        XCTAssertEqual(writes, 1)
        XCTAssertEqual(state.wrappedValue, [])
    }
}
