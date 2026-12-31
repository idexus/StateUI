// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// What an arrangement says of its two bars, the one at its pages' top and the one at their foot: of both at once, or of
/// one by its edge.
@MainActor
final class BarEdgeTests: XCTestCase {
    private typealias Said = [MemberValue?]

    /// The looks and the spacings `bars` says: of the top's items and the foot's, then the room between their groups.
    private func said(_ bars: some PropertyContainer) -> Said {
        let properties = bars.node.properties
        return [properties["barItemLook"], properties["bottomBarItemLook"],
                properties["barGroupSpacing"], properties["bottomBarGroupSpacing"]]
    }

    private let stack = NavigationStack(State(wrappedValue: [Int]()).projectedValue) { Text("Page") } destination: { _ in Text("Next") }
    private let (plain, glass) = (BarItemLook.plain.memberValue, BarItemLook.glass.memberValue)

    /// With no edge a word is both bars'; with one it is that bar's alone, the other left as it was - unsaid too - and of
    /// two said of one bar the later stands.
    func testAWordIsBothBarsOrTheOneOfItsEdge() {
        XCTAssertEqual(said(stack.barItemLook(.plain).barGroupSpacing(6)), [plain, plain, .number(6), .number(6)])
        XCTAssertEqual(said(stack.barItemLook(.plain, at: .top).barGroupSpacing(6, at: .top)), [plain, nil, .number(6), nil])
        XCTAssertEqual(said(stack.barItemLook(.plain, at: .bottom).barGroupSpacing(6, at: .bottom)), [nil, plain, nil, .number(6)])
        XCTAssertEqual(said(stack.barItemLook(.plain).barItemLook(.glass, at: .bottom)), [plain, glass, nil, nil])
        XCTAssertEqual(said(stack.barItemLook(.glass, at: .bottom).barItemLook(.plain)), [plain, plain, nil, nil])
        XCTAssertEqual(said(SidebarView { Text("a") } detail: { Text("b") }.barItemLook(.glass)), [glass, glass, nil, nil])
        XCTAssertEqual(said(TabView([0]) { _ in Text("a") }.barItemLook(.glass)), [glass, glass, nil, nil])
    }

    /// The same word means the same where the type is only known to be a `BarElement`; a toolbar among views, and its style,
    /// is one bar, and nothing is said of a foot it has not.
    func testAWordIsTheSameThroughAnyBarElement() {
        func plainly<Bars: BarElement>(_ bars: Bars) -> Said where Bars.Modified == Bars { said(bars.barItemLook(.plain)) }
        XCTAssertEqual(plainly(stack), [plain, plain, nil, nil])
        XCTAssertEqual(plainly(Toolbar { Button("Bold") {} }), [plain, nil, nil, nil])
        XCTAssertEqual(plainly(Style<Toolbar>()), [plain, nil, nil, nil])
    }

    /// A state is both bars' or one's as a value is, and a value said after it of one bar takes that bar from it.
    func testAStateIsBothBarsOrTheOneOfItsEdge() {
        let look = State(wrappedValue: BarItemLook.glass)
        let (top, foot) = (BarElementContract.barItemLook.token, BottomBarElementContract.bottomBarItemLook.token)
        let driven = stack.barItemLook(.plain).barItemLook(look.projectedValue).node
        XCTAssertEqual([driven.driven[top] != nil, driven.driven[foot] != nil], [true, true])
        let foots = stack.barItemLook(look.projectedValue).barItemLook(.plain, at: .bottom).node
        XCTAssertEqual([foots.driven[top] != nil, foots.driven[foot] != nil], [true, false])
        XCTAssertEqual(foots.properties[foot], plain)
    }
}
