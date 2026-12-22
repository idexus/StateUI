// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// What an inset asks of its room and where it stands its children, measured as a toolkit measures: a rail 100 wide,
/// a heading 20 tall, words two lines - 40 - in less than 250.
@MainActor
final class InsetPlacesTests: XCTestCase {
    private let room = Rect(x: 0, y: 0, width: 300, height: 180)
    /// The proposals each view was measured in, by its words.
    private var asked: [String: [(Double?, Double?)]] = [:]

    private func mounted(_ tree: @escaping () -> Node) throws -> MountedElement {
        let bench = LayoutBench()
        bench.mounted(tree)
        return try XCTUnwrap(bench.element(.page)?.wrappedContentOrFirst)
    }

    /// Measures a view as the toolkit would: an inset by its own arithmetic, words by what they say.
    private func measure(_ element: MountedElement, _ width: Double?, _ height: Double?) -> Size {
        if element.type == .safeAreaInset {
            return element.insetSize(width: width, height: height, standardSpacing: 8, measure: measure) ?? .zero
        }
        let words = element.first(type: .text)?.value(.text)?.string ?? ""
        asked[words, default: []].append((width, height))
        if element.first(type: .text)?.bool(.isVisible) == false { return .zero }
        switch words {
        case "Rail": return Size(width: 100, height: height ?? 180)
        case "Heading": return Size(width: width ?? 300, height: 20)
        case "Wide": return Size(width: 500, height: height ?? 180)
        default: return Size(width: width ?? 300, height: (width ?? 300) < 250 ? 40 : 20)
        }
    }

    private func places(_ inset: MountedElement, space: LayoutSpace? = nil) throws -> InsetPlaces {
        try XCTUnwrap(inset.insetPlaces(in: room, space: space, standardSpacing: 8, measure: measure))
    }

    /// A RAIL NARROWS WHAT STANDS BESIDE IT: the words are measured in the width it leaves, and wrap.
    func testARailNarrowsTheWordsBesideIt() throws {
        let inset = try mounted { Text("Body").safeAreaInset(edge: .start, spacing: 0) { Text("Rail") }.node }
        let size = inset.insetSize(width: 300, height: 180, standardSpacing: 8, measure: measure)
        XCTAssertEqual(size, Size(width: 300, height: 180))
        XCTAssertEqual(asked["Body"]?.last?.0, 200, "in what the rail leaves")
        let placed = try places(inset)
        XCTAssertEqual(placed.layer, Rect(x: 0, y: 0, width: 100, height: 180))
        XCTAssertEqual(placed.content, Rect(x: 100, y: 0, width: 200, height: 180))
    }

    /// AN INSET AT THE START STANDS WHERE ITS DIRECTION STARTS: the right, right to left.
    func testARailStandsWhereItsDirectionStarts() throws {
        let inset = try mounted {
            Text("Body").safeAreaInset(edge: .start, spacing: 0) { Text("Rail") }.layoutDirection(.rightToLeft).node
        }
        let placed = try places(inset)
        XCTAssertEqual(placed.layer, Rect(x: 200, y: 0, width: 100, height: 180))
        XCTAssertEqual(placed.content, Rect(x: 0, y: 0, width: 200, height: 180))
    }

    /// AN INSET DEEPER THAN ITS ROOM TAKES THE ROOM AND NO MORE: what it leaves is nothing, never less.
    func testAnInsetDeeperThanItsRoomTakesTheRoom() throws {
        let inset = try mounted { Text("Body").safeAreaInset(edge: .start, spacing: 8) { Text("Wide") }.node }
        let placed = try places(inset)
        XCTAssertEqual(placed.layer.width, 300)
        XCTAssertEqual(placed.content?.width, 0)
        XCTAssertGreaterThanOrEqual(placed.content?.x ?? -1, 0)
    }

    /// AN INSET WHOSE VIEW IS HIDDEN TAKES NOTHING: its content stands in the whole room.
    func testAnInsetWhoseViewIsHiddenTakesNothing() throws {
        let inset = try mounted { Text("Body").safeAreaInset(edge: .top, spacing: 8) { Text("Heading").isVisible(false) }.node }
        let placed = try places(inset)
        XCTAssertEqual(placed.layer.height, 0)
        XCTAssertEqual(placed.content, room)
    }

    /// CONTENT IGNORING THE SAFE AREA AT THE START RUNS UNDER THE RAIL: the whole room, the rail over it.
    func testContentIgnoringTheStartRunsUnderTheRail() throws {
        let inset = try mounted {
            VStack { Text("Body") }.ignoresSafeArea(.start).safeAreaInset(edge: .start, spacing: 0) { Text("Rail") }.node
        }
        let placed = try places(inset)
        XCTAssertEqual(placed.layer, Rect(x: 0, y: 0, width: 100, height: 180))
        XCTAssertEqual(placed.content, room)
    }

    /// AN INSET NESTED IN ANOTHER STANDS IN WHAT THE OUTER LEFT: the outer heading runs the whole top, the rail stands
    /// under it, the words beside the rail - each inset in the whole room, handing the next what stays safe.
    func testAnInsetNestedInAnotherStandsInWhatTheOuterLeft() throws {
        let outer = try mounted {
            Text("Body").safeAreaInset(edge: .start, spacing: 0) { Text("Rail") }
                .safeAreaInset(edge: .top, spacing: 0) { Text("Heading") }
                .node
        }
        let first = try places(outer)
        XCTAssertEqual(first.layer, Rect(x: 0, y: 0, width: 300, height: 20))
        XCTAssertEqual(first.content, room, "the inner inset stands in the whole room")
        XCTAssertEqual(first.contentSpace.safe, Rect(x: 0, y: 20, width: 300, height: 160))

        let inner = try XCTUnwrap(outer.wrappedContent)
        let second = try places(inner, space: first.contentSpace)
        XCTAssertEqual(second.layer, Rect(x: 0, y: 20, width: 100, height: 160))
        XCTAssertEqual(second.content, Rect(x: 100, y: 20, width: 200, height: 160))
        XCTAssertEqual(asked["Rail"]?.last?.1, 160, "the rail measured in the height the heading left")
    }
}

extension MountedElement {
    /// The content a page holds, past a wrapper's role: the element itself where it wraps nothing.
    fileprivate var wrappedContentOrFirst: MountedElement? { arrangedChildren.first }
}
