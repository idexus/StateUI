// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@testable import GalleryUI
@_spi(Host) @testable import StateUI
import XCTest

/// The Loading items sample's list loads thirty more as its end nears, up to three hundred.
@MainActor final class LoadingItemsSampleTests: XCTestCase {
    /// A LOAD STOPS AT THREE HUNDRED: earlier items put first leave 280, and the end brings twenty more, not thirty.
    func testALoadStopsAtThreeHundred() async throws {
        let list = try XCTUnwrap(LoadingItemsSample().examples.first).view
        func nodes(_ node: Node) -> [Node] { [node] + node.children.flatMap { nodes($0) } }
        func page() -> [Node] { nodes(list.node.built) }
        func count() throws -> Int {
            let label = try XCTUnwrap(page().compactMap { $0.properties[TextElementContract.text.token]?.string }
                .first { $0.contains(" items, ") })
            return try XCTUnwrap(Int(label.prefix { $0.isNumber }))
        }

        for _ in 0..<5 {
            let button = try XCTUnwrap(page().first { $0.properties[TextElementContract.text.token]?.string == "Earlier" })
            try await XCTUnwrap(button.events[ClickElementContract.clicked.token]?.first).run()
        }
        XCTAssertEqual(try count(), 280)
        let load = try XCTUnwrap(page().compactMap { $0.events[ItemsViewContract.endReached.token]?.first }.first)
        try await load.run()
        XCTAssertEqual(try count(), 300, "a load past 280 stops at three hundred")
    }

    /// A LOAD NEVER DROPS AN ITEM: earlier items put first while a load waits, the load adds what is left of its
    /// three hundred - nothing past it - and every item that stood stands after it.
    func testALoadNeverDropsTheItemsThatStood() async throws {
        let list = try XCTUnwrap(LoadingItemsSample().examples.first).view
        func nodes(_ node: Node) -> [Node] { [node] + node.children.flatMap { nodes($0) } }
        func page() -> [Node] { nodes(list.node.built) }
        func has(_ word: String) -> Bool {
            page().contains { $0.properties[TextElementContract.text.token]?.string == word }
        }
        func earlier() async throws {
            let button = try XCTUnwrap(page().first { $0.properties[TextElementContract.text.token]?.string == "Earlier" })
            try await XCTUnwrap(button.events[ClickElementContract.clicked.token]?.first).run()
        }
        func standsItem29() throws -> Bool {
            let item = try XCTUnwrap(page().first { $0.itemIdentities != nil })
            return !(item.itemIdentities?(29) ?? []).isEmpty
        }
        for _ in 0..<5 { try await earlier() }
        XCTAssertTrue(try standsItem29())
        let load = try XCTUnwrap(page().compactMap { $0.events[ItemsViewContract.endReached.token]?.first }.first)
        let pending = Task { @MainActor in try await load.run() }
        for _ in 0..<100 {
            guard !has("Loading") else { break }
            await Task.yield()
        }
        XCTAssertTrue(has("Loading"))
        try await earlier()
        XCTAssertTrue(try standsItem29())
        try await pending.value
        XCTAssertTrue(try standsItem29(), "a load drops no item that stood")
    }
}
