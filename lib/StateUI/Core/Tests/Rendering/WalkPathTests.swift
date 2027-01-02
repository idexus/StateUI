// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// Where a walk stands, as keys and as one number: the number of the keys it holds, whatever the walk asked before,
// and worked once an element however deep the tree is.

import XCTest
@_spi(Host) @testable import StateUI

/// One line of words, a body of its own.
private struct Line: View {
    let words: String

    var body: some View { AnyView(node: label(words)) }
}

@MainActor
final class WalkPathTests: XCTestCase {
    /// The number of `keys`, worked from the root.
    private func number(of keys: [ElementID]) -> PathNumber {
        keys.reduce(PathNumber()) { PathNumber($1).under($0) }
    }

    /// A PLACE'S NUMBER IS ITS KEYS' ALONE: asked on the way down, on the way back up, after a sibling entered in an
    /// element's place and after a way nobody asked on.
    func testAPlacesNumberIsItsKeysAlone() {
        var path = WalkPath()
        XCTAssertEqual(path.number, PathNumber(), "the root's own place")

        path.enter(.numbered(1))
        path.enter(.named("row"))
        path.enter(.numbered(3))
        let first = path.number
        XCTAssertEqual(first, number(of: [.numbered(1), .named("row"), .numbered(3)]))
        XCTAssertEqual(path.number, first, "asked again")

        path.leave()
        path.enter(.numbered(4))
        XCTAssertEqual(path.number, number(of: [.numbered(1), .named("row"), .numbered(4)]), "a sibling in its place")

        path.leave()
        XCTAssertEqual(path.number, number(of: [.numbered(1), .named("row")]), "on the way back up")

        path.leave()
        path.enter(.named("other"))
        path.enter(.numbered(3))
        path.leave()
        path.leave()
        path.enter(.named("last"))
        path.enter(.numbered(3))
        XCTAssertEqual(path.number, number(of: [.numbered(1), .named("last"), .numbered(3)]), "after a way nobody asked on")
        XCTAssertEqual(path.keys, [.numbered(1), .named("last"), .numbered(3)])
        XCTAssertNotEqual(path.number, first)
    }

    /// A RENDER WORKS A PLACE ONCE AN ELEMENT, HOWEVER DEEP THE TREE: a hundred composed views under forty stacks
    /// cost the elements there are, not the way from the root to each.
    func testARenderWorksAPlaceOnceAnElement() {
        let (depth, count) = (40, 100)
        var tree = stack((0..<count).map { Line(words: "\($0)").node })
        for _ in 1..<depth { tree = stack([tree]) }
        let differ = Differ()

        _ = differ.reconcile(nil, with: tree)

        XCTAssertEqual(differ.path.keys, [], "every element left")
        XCTAssertGreaterThanOrEqual(differ.path.worked, count, "each view's place asked")
        XCTAssertLessThanOrEqual(differ.path.worked, depth + count, "a key an element")
    }
}
