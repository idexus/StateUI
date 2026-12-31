// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import StateUITesting
import XCTest

/// A layout's view opening its item in a test window: a click opens it, and a double-click opens it once.
@MainActor final class LayoutInputTests: XCTestCase {
    func testAClickOpensALayoutsItemAndADoubleClickOpensItOnce() async throws {
        var opened: [Int] = []
        let window = try await TestWindow {
            Layout([0, 1, 2]) { index in Rectangle().fill(.red).accessibilityIdentifier("view.\(index)") } placements: { _ in
                (0..<3).map { Placement(Rect(x: Double($0) * 30, y: 0, width: 20, height: 20)) }
            }
            .onItemActivated { opened.append($0) }
            .width(100).height(40)
        }

        try await window.element("view.1").perform(.tap(count: 1))
        XCTAssertEqual(opened, [1], "a click opens the item")
        try await window.element("view.2").perform(.tap(count: 2))
        XCTAssertEqual(opened, [1, 2], "a double-click opens it once")
        try await window.close()
    }

    func testAClickOpensTheCardInFrontAndADoubleClickOpensItOnce() async throws {
        var opened: [String] = []
        let window = try await TestWindow {
            CarouselView(["one", "two", "three"], id: \.self) { name in
                Text(name).accessibilityIdentifier("card.\(name)")
            }
            .onItemActivated { opened.append($0) }
            .width(300).height(200)
        }

        try await window.element("card.one").perform(.tap(count: 1))
        try await turns(of: window) { opened.count == 1 }
        XCTAssertEqual(opened, ["one"], "a click opens the card in front")
        try await window.element("card.one").perform(.tap(count: 2))
        try await turns(of: window) { opened.count == 2 }
        // A second run would have begun with the first, in the same turn, its press shown as long: due as it opens.
        try await turns(of: window, at: 10) { opened.count > 2 }
        XCTAssertEqual(opened, ["one", "one"], "a double-click opens it once")
        try await window.close()
    }

    /// The window's turns until `done`, at `most` - a hundred - a few milliseconds apart: a card shows its press a
    /// moment before it opens.
    private func turns(of window: TestWindow, at most: Int = 100, until done: () -> Bool) async throws {
        for _ in 0..<most {
            guard !done() else { break }
            try await Task.sleep(for: .milliseconds(5))
            try await window.flush()
        }
    }
}
