import XCTest
import StateUI
@testable import StudioUI

@MainActor final class DeskGeometryTests: XCTestCase {
    /// A proposal holds the candidate and writes nothing; the layout replaced while the drag goes on, the same point
    /// proposes another move, so the surface refuses a lift previewed before; left alone, it proposes the same.
    func testAProposalHoldsTheCandidateAndFollowsTheLayoutAsItStands() throws {
        let desk = DeskSession(documents: StudioDocuments())
        desk.layout = .initial()
        let input = DeskGeometry()
        let frame = Rect(x: 0, y: 0, width: 400, height: 300)
        input.surface = frame
        input.panels[2] = frame
        let tab = DeskSource.opening(OpeningID(number: 1)), edge = Point(x: 390, y: 150)
        func propose() -> DeskGeometry.Preview? { input.proposal(tab, at: edge, direction: .leftToRight, session: desk) }
        let before = desk.layout
        let previewed = try XCTUnwrap(propose())
        XCTAssertEqual(desk.layout, before, "a proposal writes nothing")
        XCTAssertEqual(propose(), previewed, "the layout left alone proposes the same")
        desk.edit { $0.restore(before) }
        XCTAssertNotEqual(propose(), previewed, "the layout replaced proposes another move")
        XCTAssertNil(input.proposal(tab, at: Point(x: 500, y: 500), direction: .leftToRight, session: desk))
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
