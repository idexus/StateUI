// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// How large a sheet stands on a wide screen, the same on every host: as large as its page asks within the
/// platform's room, the room's standard size for a page that asks none.
@MainActor
final class SheetSizeArithmeticTests: XCTestCase {
    private let room = SheetRoom(
        least: Size(width: 320, height: 180),
        standard: Size(width: 560, height: 480),
        most: Size(width: 900, height: 700))

    private func node(_ id: String, _ type: NodeType, _ children: [HostPatch] = []) -> HostPatch {
        var patch = HostPatch(id: .named(id), type: type)
        patch.children = .arranged(children)
        return patch
    }

    /// The page the window's one sheet presents, the sheet holding `presented`.
    private func presented(_ presented: HostPatch) throws -> MountedElement {
        var sheet = node("sheet", .sheet, [presented])
        sheet.properties[.isPresented] = .bool(true)
        let runtime = HostRuntime.still()
        runtime.tree.apply(node("window", .window, [node("beneath", .page, [sheet])]), complete: true)
        let window = try XCTUnwrap(runtime.tree.root)
        return try XCTUnwrap(window.first(id: .named("sheet"))?.children.first)
    }

    func testAPageStandsAsLargeAsItAsksWithinTheRoom() throws {
        let page = try presented(node("page", .page, [node("words", .text)]))
        var offered: [Double] = []

        let size = SheetSizeArithmetic.size(of: page, in: room, foot: 0) { width in
            offered.append(width)
            return Size(width: 400, height: 260)
        }

        XCTAssertEqual(size, Size(width: 400, height: 260))
        XCTAssertEqual(offered, [900], "measured at the most width")
        XCTAssertEqual(SheetSizeArithmetic.size(of: page, in: room, foot: 0) { _ in Size(width: 80, height: 40) },
                       Size(width: 320, height: 180), "no smaller than the least")
        XCTAssertEqual(SheetSizeArithmetic.size(of: page, in: room, foot: 0) { _ in Size(width: 900, height: 2000) },
                       Size(width: 900, height: 700), "no larger than the most: the page scrolls in it")
    }

    /// The bar at the page's foot takes its height beside the page, never of it; a sheet at the standard size holds both.
    func testTheBarAtAPagesFootStandsUnderWhatThePageAsks() throws {
        let page = try presented(node("page", .page, [node("words", .text)]))
        XCTAssertEqual(SheetSizeArithmetic.size(of: page, in: room, foot: 40) { _ in Size(width: 400, height: 260) },
                       Size(width: 400, height: 300))
        XCTAssertEqual(SheetSizeArithmetic.size(of: page, in: room, foot: 40) { _ in Size(width: 400, height: 690) },
                       Size(width: 400, height: 700), "within the most")
        let stack = try presented(node("stack", .navigationStack, [node("page", .page)]))
        XCTAssertEqual(SheetSizeArithmetic.size(of: stack, in: room, foot: 40) { _ in Size(width: 0, height: 0) }, room.standard)
    }

    func testAStackTabsAndASidebarViewStandAtTheStandardSize() throws {
        for type in [NodeType.navigationStack, .tabView, .sidebarView] {
            let arrangement = try presented(node("arrangement", type, [node("page", .page)]))
            XCTAssertFalse(SheetSizeArithmetic.asks(arrangement), "\(type)")
            XCTAssertEqual(SheetSizeArithmetic.size(of: arrangement, in: room, foot: 0) { _ in Size(width: 10,
                height: 10) },
                           room.standard, "\(type)")
        }
    }

    func testAPageHoldingAViewThatTakesItsRoomStandsAtTheStandardSize() throws {
        for type in NodeType.roomTakingTypes {
            let page = try presented(node("page", .page, [node("column", .stack, [node("words", .text), node("taker", type)])]))
            XCTAssertFalse(SheetSizeArithmetic.asks(page), "\(type)")
        }
    }

    func testAPageAnAnchorHoldsAsksAsThePage() throws {
        XCTAssertTrue(SheetSizeArithmetic.asks(try presented(node("anchor", .anchor,
            [node("page", .page, [node("words", .text)])]))))
        XCTAssertFalse(SheetSizeArithmetic.asks(try presented(node("anchor", .anchor,
            [node("stack", .navigationStack)]))))
    }

    func testAWindowSmallerThanTheLeastHoldsASheetAtTheLeast() throws {
        let page = try presented(node("page", .page, [node("words", .text)]))
        let stack = try presented(node("stack", .navigationStack, [node("page", .page)]))
        let unsized = SheetRoom(least: room.least, standard: room.standard, most: Size(width: -48, height: -48))

        XCTAssertEqual(SheetSizeArithmetic.size(of: page, in: unsized, foot: 0) { _ in .init(width: 400, height: 300) },
            room.least)
        XCTAssertEqual(SheetSizeArithmetic.size(of: stack, in: unsized, foot: 0) { _ in .init(width: 0, height: 0) }, room.least)
    }

    func testTheStandardSizeStaysWithinTheMost() throws {
        let stack = try presented(node("stack", .navigationStack, [node("page", .page)]))
        let small = SheetRoom(least: room.least, standard: room.standard, most: Size(width: 500, height: 400))

        XCTAssertEqual(SheetSizeArithmetic.size(of: stack, in: small, foot: 0) { _ in .init(width: 0, height: 0) }, small.most)
    }
}
