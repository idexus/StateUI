import XCTest
import StateUI
@testable import StudioUI

@MainActor final class DeskGeometryTests: XCTestCase {
    func testPreviewHoldsTheCandidateAndCancelAndLateDropNeverWriteIt() throws {
        let desk = DeskSession(documents: StudioDocuments())
        desk.layout = .initial()
        let input = DeskGeometry()
        let frame = Rect(x: 0, y: 0, width: 400, height: 300)
        input.surface = frame
        input.panels[2] = frame
        let tab = DeskSource.opening(OpeningID(number: 1)), edge = Point(x: 390, y: 150)
        func send(_ phase: GesturePhase) { input.receive(tab, phase: phase, point: edge, direction: .leftToRight, session: desk) }
        let before = desk.layout
        send(.began)
        send(.changed)
        let expected = try XCTUnwrap(input.preview?.layout)
        XCTAssertEqual(before, desk.layout)
        send(.cancelled)
        XCTAssertNil(input.preview)
        XCTAssertEqual(before, desk.layout)
        send(.began)
        send(.changed)
        desk.edit { $0.restore(before) }
        let replaced = desk.layout
        send(.ended)
        XCTAssertEqual(desk.layout, replaced)
        desk.layout = before
        send(.began)
        send(.changed)
        send(.ended)
        XCTAssertEqual(desk.layout, expected)
    }

    func testReadingDirectionSwapsTheEdgeAndOrderInAHeader() {
        let layout = DeskLayout.initial()
        let input = DeskGeometry()
        input.panels[2] = Rect(x: 50, y: 10, width: 400, height: 300)
        let left = Point(x: 55, y: 90)
        XCTAssertEqual(input.target(at: left, layout: layout, direction: .rightToLeft, narrow: false), .edge(2, .end))
        XCTAssertEqual(input.target(at: left, layout: layout, direction: .leftToRight, narrow: false), .edge(2, .start))
        input.headers[2] = Rect(x: 50, y: 10, width: 400, height: 36)
        input.tabs[OpeningID(number: 1)] = Rect(x: 350, y: 10, width: 50, height: 36)
        XCTAssertEqual(input.target(at: Point(x: 400, y: 15), layout: layout, direction: .rightToLeft, narrow: false),
                       .panel(2, before: OpeningID(number: 1)))
    }
}
