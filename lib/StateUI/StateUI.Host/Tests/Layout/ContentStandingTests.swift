// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// Where a room's content stands in its layout space: the insets along its content path allocated once, the content
/// in what they leave, and the one clearance its scroller keeps.
@MainActor
final class ContentStandingTests: XCTestCase {
    /// A window 400 by 800, its bars over the top 60 and the foot's 30.
    private let space = LayoutSpace(
        whole: Rect(x: 0, y: 0, width: 400, height: 800), safe: Rect(x: 0, y: 60, width: 400, height: 710),
        ground: Rect(x: 0, y: 0, width: 400, height: 800))

    /// Rows, under two top insets written one after the other: the last written outermost, 30 deep, the first 20.
    private func rows(ignoring edges: SafeAreaEdges) -> Node {
        VStack { ScrollView { Text("Row") } }.ignoresSafeArea(edges)
            .safeAreaInset(edge: .top) { Text("Inner") }
            .safeAreaInset(edge: .top) { Text("Outer") }
            .node
    }

    /// Each inset as deep as the words in its layer say: the outer 30, the inner 20.
    private func depth(_ inset: MountedElement, _ across: Double) -> Double {
        inset.insetLayer?.first(type: .text)?.value(.text) == .string("Outer") ? 30 : 20
    }

    private func standing(_ tree: @escaping () -> Node, in space: LayoutSpace? = nil) throws -> ContentStanding {
        let bench = LayoutBench()
        bench.mounted(tree)
        let page = try XCTUnwrap(bench.element(.page))
        return page.contentStanding(in: space ?? self.space, depth: depth)
    }

    /// CONTENT RUNNING UNDER THE INSETS AND THE BARS KEEPS ALL OF THEM CLEAR, EACH COUNTED ONCE: the bars' 60, the
    /// outer inset's 30 and the inner's 20 - 110 - its rows from the window's top.
    func testContentUnderEveryInsetKeepsTheirSumClearOnce() throws {
        let under = try standing { self.rows(ignoring: .top) }
        XCTAssertEqual(under.places.map(\.layer), [
            Rect(x: 0, y: 60, width: 400, height: 30), Rect(x: 0, y: 90, width: 400, height: 20),
        ], "the outer against the bars, the inner against the outer")
        XCTAssertEqual(under.content, Rect(x: 0, y: 0, width: 400, height: 770), "from the window's top")
        XCTAssertEqual(under.scroller?.type, .scrollView)
        XCTAssertEqual(under.clearance, Clearance(top: 110, left: 0, bottom: 0, right: 0), "60 + 30 + 20, once")
    }

    /// CONTENT STANDING CLEAR STANDS BELOW EVERY INSET AND KEEPS NOTHING CLEAR.
    func testContentStandingClearKeepsNothingClear() throws {
        let clear = try standing { self.rows(ignoring: []) }
        XCTAssertEqual(clear.content, Rect(x: 0, y: 110, width: 400, height: 660))
        XCTAssertEqual(clear.clearance, .none)
    }

    /// A ROOM WITH NO INSET STANDS ITS CONTENT AS THE SAFE AREA SAYS: the same room and clearance a page's own
    /// arithmetic gives.
    func testARoomWithNoInsetStandsItsContentAsTheSafeAreaSays() throws {
        let plain = try standing { VStack { ScrollView { Text("Row") } }.ignoresSafeArea(.vertical).node }
        let room = SafeAreaArithmetic.room(
            safe: space.safe, whole: space.whole, edges: .vertical, direction: .leftToRight)
        XCTAssertTrue(plain.places.isEmpty)
        XCTAssertEqual(plain.content, room)
        XCTAssertEqual(plain.clearance, SafeAreaArithmetic.clearance(room: room, safe: space.safe))
    }

    /// A SCOPE ON THE CONTENT PATH PASSES ITS CONTENT'S EDGES ON, AND ITS PARKING PLACE IS NO CONTENT.
    func testAScopeOnThePathPassesItsContentsEdgesOn() throws {
        let scoped = try standing {
            VStack { ScrollView { Text("Row") } }.ignoresSafeArea(.top).identityScope(keeping: [1])
                .safeAreaInset(edge: .top) { Text("Outer") }
                .node
        }
        XCTAssertEqual(scoped.places.count, 1)
        XCTAssertEqual(scoped.scroller?.type, .scrollView)
        XCTAssertEqual(scoped.clearance.top, 90, "the bars' 60 and the inset's 30")
    }

    /// AN INSET'S SPACING STANDS BETWEEN IT AND WHAT IT LEAVES - THE TWO TOUCHING WHERE IT SAYS NONE - AND A HIDDEN INSET
    /// TAKES NOTHING.
    func testSpacingStandsBetweenAndAHiddenInsetTakesNothing() throws {
        let spaced = try standing {
            VStack { Text("Body") }.safeAreaInset(edge: .top, spacing: 16) { Text("Outer") }.node
        }
        XCTAssertEqual(spaced.content.y, 60 + 30 + 16, "apart by its spacing")
        let touching = try standing {
            VStack { Text("Body") }.safeAreaInset(edge: .top) { Text("Outer") }.node
        }
        XCTAssertEqual(touching.content.y, 60 + 30, "touching, where it says none")

        let hidden = try standing {
            VStack { Text("Body") }.safeAreaInset(edge: .top) { Text("Outer").isVisible(false) }.node
        }
        XCTAssertEqual(hidden.content.y, 60, "nothing taken")
    }

    /// AN ANCHOR STANDING FOR AN INSET'S CONTENT IS NEVER ITS LAYER: a hidden banner takes nothing, a shown one its
    /// depth, whatever the content stands on.
    func testAnAnchorIsNeverTheInsetsLayer() throws {
        for shows in [false, true] {
            let other = false
            let bench = LayoutBench()
            bench.mounted {
                ViewScope { if other { Text("Other") } else { Text("Body") } }
                    .onCreated {}
                    .safeAreaInset(edge: .top, spacing: 8) { Text("Banner").isVisible(shows) }
                    .node
            }
            let page = try XCTUnwrap(bench.element(.page))
            XCTAssertEqual(bench.element(.safeAreaInset)?.children.first?.type, .anchor)
            var measured = 0
            let result = page.contentStanding(in: space) { _, _ in
                measured += 1
                return 30
            }
            XCTAssertEqual(measured, shows ? 1 : 0, "shown: \(shows)")
            XCTAssertEqual(result.places.first?.reserved, shows ? 38 : 0, "shown: \(shows)")
            XCTAssertEqual(result.content.y, shows ? 98 : 60, "shown: \(shows)")
        }
    }

    /// AN INSET AT THE START STANDS AT THE START ITS CONTENT'S DIRECTION LAYS OUT: THE RIGHT, RIGHT TO LEFT.
    func testAnInsetAtTheStartStandsWhereItsDirectionStarts() throws {
        let rail = try standing {
            VStack { Text("Body") }.safeAreaInset(edge: .start) { Text("Outer") }
                .layoutDirection(.rightToLeft).node
        }
        XCTAssertEqual(rail.places.first?.side, .right)
        XCTAssertEqual(rail.content, Rect(x: 0, y: 60, width: 370, height: 710))
    }
}
