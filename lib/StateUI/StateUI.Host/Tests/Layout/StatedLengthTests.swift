// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// A length a view states, as its layout reads it while it travels: a spring that passes its end goes below nothing on
/// the way to nothing, which is no asking to be measured.
/// Design: docs/design/host/layout.md#a-length-below-nothing
@MainActor
final class StatedLengthTests: XCTestCase {
    private let bench = LayoutBench()
    private let loose = MotionLaw.spring(response: .milliseconds(300), damping: 0.4)

    /// Every length the view's layout read on the frames of the way, the least the animation itself reached beside.
    private func way(_ property: PropertyKey, of read: (LayoutValues) -> Double?) throws -> (read: [Double?], least: Double) {
        let view = try XCTUnwrap(bench.element(.rectangle))
        var (lengths, least) = ([Double?](), Double.infinity)
        for _ in 0..<90 {
            bench.cycle()
            lengths.append(read(view.layoutValues))
            least = min(least, view.number(property) ?? 0)
        }
        return (lengths, least)
    }

    private func standsAtNothing(_ way: (read: [Double?], least: Double), _ what: String) {
        XCTAssertLessThan(way.least, 0, "\(what): the spring never passed nothing, so nothing was proved")
        XCTAssertFalse(way.read.contains(nil), "\(what): measured by its own size on the way")
        XCTAssertEqual(way.read.compactMap { $0 }.min(), 0, "\(what): never below nothing")
        XCTAssertEqual(way.read.last ?? nil, 0, "\(what): at rest")
    }

    /// A LENGTH SPRINGING TO NOTHING STANDS AT NOTHING AS IT PASSES IT, never at the view's own: a width, and a most,
    /// which would otherwise be no bound at all.
    func testALengthPassingNothingIsNothing() throws {
        let width = State(wrappedValue: 40.0)
        bench.mounted {
            Rectangle().width(width.projectedValue).motionLaw(self.loose, for: width.projectedValue).node
        }
        width.wrappedValue = 0
        bench.runtime?.pump.turn()
        standsAtNothing(try way(VisualElementContract.width.token) { $0.width }, "bound")

        let most = State(wrappedValue: 40.0)
        bench.mounted {
            Rectangle().maximumHeight(most.projectedValue).motionLaw(self.loose, for: most.projectedValue).node
        }
        most.wrappedValue = 0
        bench.runtime?.pump.turn()
        standsAtNothing(try way(VisualElementContract.maximumHeight.token) { $0.maximumHeight }, "a most")
    }

    /// A NEGATIVE LENGTH THE AUTHOR SAYS ASKS TO BE MEASURED STILL, described and bound.
    func testANegativeLengthSaidAsksToBeMeasured() throws {
        bench.mounted { Rectangle().width(-1).node }
        XCTAssertNil(try XCTUnwrap(bench.element(.rectangle)).layoutValues.width)

        let width = State(wrappedValue: -1.0)
        bench.mounted { Rectangle().width(width.projectedValue).node }
        bench.cycle()
        XCTAssertNil(try XCTUnwrap(bench.element(.rectangle)).layoutValues.width)
    }
}
