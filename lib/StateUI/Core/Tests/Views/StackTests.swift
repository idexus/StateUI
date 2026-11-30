// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

@MainActor
final class StackTests: XCTestCase {
    func testAnAxisChangeKeepsTheStackAndItsChildren() {
        let renders = Renders()
        let first = renders.render(HStack { TextField("Search").id("field") }.node)
        let changed = renders.render(VStack { TextField("Search").id("field") }.node)

        XCTAssertEqual(changed.type, first.type)
        XCTAssertEqual(changed.id, first.id)
        XCTAssertEqual(first.properties[StackContract.orientation.token], Orientation.horizontal.memberValue)
        XCTAssertEqual(changed.properties, [StackContract.orientation.token: Orientation.vertical.memberValue])
        XCTAssertFalse(changed.replace)
        guard case .unchanged = changed.children else { return XCTFail("The children stay in place") }
    }

    func testTheShortFormsDescribeTheSameStack() {
        let row: Stack = HStack { Text("One") }
        let column: Stack = VStack { Text("One") }

        for (orientation, short) in [(Orientation.horizontal, row), (.vertical, column)] {
            let explicit = Stack(orientation) { Text("One") }
            let renders = Renders()
            _ = renders.render(explicit.node)
            XCTAssertTrue(renders.render(short.node).isEmpty)
        }

        XCTAssertEqual(HStack().node.properties, Stack(.horizontal).node.properties)
        XCTAssertEqual(VStack().node.properties, Stack(.vertical).node.properties)
    }

    func testTheGapBetweenLinesCanBeAbsentZeroOrBoundIndependently() {
        let itemGap = State(wrappedValue: 8.0)
        let lineGap = State(wrappedValue: 0.0)
        for orientation in [Orientation.horizontal, .vertical] {
            let plain = Stack(orientation).wraps(true).spacing(8)
            XCTAssertNil(plain.node.properties[StackElementContract.lineSpacing.token])
            XCTAssertEqual(plain.lineSpacing(0).node.properties, Stack(orientation).lineSpacing(0).wraps(true).spacing(8).node.properties)
            XCTAssertEqual(plain.lineSpacing(0).node.properties[StackElementContract.lineSpacing.token], .number(0))

            let patch = Renders().render(Stack(orientation)
                .spacing(itemGap.projectedValue).lineSpacing(lineGap.projectedValue).node)
            XCTAssertEqual(patch.driven?[StackElementContract.spacing.token]?.door, .animated)
            XCTAssertEqual(patch.driven?[StackElementContract.lineSpacing.token]?.door, .animated)
        }
    }

    func testTheOrientationStyleChangesEvenWhenAChildStays() {
        let keyed = StyleKey<Stack>("panel")
        let styles = StyleSheet {
            Style<Stack>(orientation: .horizontal).lineSpacing(4)
            Style<Stack>(orientation: .vertical).wraps(true)
            Style<Stack>(keyed).lineSpacing(12)
        }
        let renders = Renders()
        let row = renders.render(HStack { Text("One") }.node, styles: styles)
        XCTAssertEqual(row.properties[StackElementContract.lineSpacing.token], .number(4))
        let column = renders.render(VStack { Text("One") }.node, styles: styles)
        XCTAssertTrue(column.clearedProperties.contains(StackElementContract.lineSpacing.token))
        XCTAssertEqual(column.properties[StackElementContract.wraps.token], .bool(true))
        let named = renders.render(Stack(.vertical) { Text("One") }.style(keyed).node, styles: styles)
        XCTAssertEqual(named.properties[StackElementContract.lineSpacing.token], .number(12))
        XCTAssertTrue(named.clearedProperties.contains(StackElementContract.wraps.token))
    }
}
