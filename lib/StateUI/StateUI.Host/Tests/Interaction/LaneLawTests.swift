// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// A phase of two axes.
private struct Orbit: LayoutParameters {
    var turn = 0.0
    var zoom = 0.0

    static var axes: [WritableKeyPath<Orbit, Double>] { [\.turn, \.zoom] }
}

/// Which law each axis of one state travels under.
@MainActor
final class LaneLawTests: XCTestCase {
    private let bench = LayoutBench()
    private let slow = MotionLaw.eased(.milliseconds(320), curve: .linear)
    private let fast = MotionLaw.eased(.milliseconds(80), curve: .linear)

    /// The law the page declares for the orbit, a class so the closure that reads it is not walked for state.
    private final class Declared {
        var law: MotionLaw = .inherited
    }

    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    private func tree(_ orbit: State<Orbit>, _ declared: Declared) -> () -> Node {
        {
            PlacementLayout([1], parameters: orbit.projectedValue) { Text("\($0)") } placements: { _, _ in
                [Placement(Rect(x: 0, y: 0, width: 10, height: 10))]
            }
            .motionLaw(declared.law, for: orbit.projectedValue)
            .node
        }
    }

    /// TWO AXES WRITTEN A FRAME APART TRAVEL EACH UNDER THE LAW ITS WRITE WAS LAID WITH: the turn a quarter of
    /// its slow way while the zoom, sent later under the fast one, has arrived. Within one cycle a state's image
    /// holds one law, the last laid, for every lane written in it.
    func testTwoAxesWrittenAFrameApartTravelEachUnderItsOwnLaw() throws {
        let (orbit, declared) = (State(wrappedValue: Orbit()), Declared())
        declared.law = slow
        bench.laid(tree(orbit, declared))

        orbit.wrappedValue.turn = 1
        bench.frames(1)
        declared.law = fast
        bench.render()
        orbit.wrappedValue.zoom = 1
        bench.frames(6)

        let standing = try XCTUnwrap(bench.standing)
        XCTAssertEqual(standing.value[1], 1, accuracy: 0.001, "the zoom under the fast law is there")
        XCTAssertTrue(standing.value[0] > 0.2 && standing.value[0] < 0.4, "the turn on its slow way: \(standing.value)")
    }
}
