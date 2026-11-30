// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@testable import StateUI
import XCTest

@MainActor
final class SplitLayoutSizingTests: XCTestCase {
    func testEqualizingAndResettingAffectsOnlyTheDirectAdjustableSlots() throws {
        typealias F = SplitLayoutFixture
        var layout = F.documents(.rows(.group([.document(1)]).size(.fixed(100)),
                                       .columns(.group([.document(2)]).size(.proportional(3)), .group([.document(3)]))
                                           .size(.automatic, minimum: 40, maximum: 200),
                                       .group([.document(4)]).size(.proportional(2))))
        let originalTree = try XCTUnwrap(layout.tree(in: layout.regions[0]))
        let branch = try F.branch(originalTree)
        let ids = branch.children.map(F.nodeID), originalSizes = layout.sizes
        let initialRevision = layout.revision
        try layout.equalize(branch.id)
        XCTAssertEqual(layout.revision, initialRevision + 1)
        for (index, id) in ids.enumerated() {
            let size = try XCTUnwrap(layout.sizes[id]), declared = try XCTUnwrap(originalSizes[id])
            XCTAssertEqual(size.minimum, declared.minimum)
            XCTAssertEqual(size.maximum, declared.maximum)
            XCTAssertEqual(size.length, declared.length)
            XCTAssertEqual(size.adjusted ?? size.length, index == 0 ? .fixed(100) : .fill)
        }
        for (id, size) in originalSizes where !ids.contains(id) { XCTAssertEqual(layout.sizes[id], size) }
        XCTAssertEqual(layout.tree(in: layout.regions[0]), originalTree)
        let equalized = layout
        try layout.equalize(branch.id)
        XCTAssertEqual(layout, equalized)
        try layout.resetSize(branch.id)
        XCTAssertEqual(layout.sizes, originalSizes)
        XCTAssertEqual(layout.revision, initialRevision + 2)
        let reset = layout
        try layout.resetSize(branch.id)
        XCTAssertEqual(layout, reset)
    }
}
