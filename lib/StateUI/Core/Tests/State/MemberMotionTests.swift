// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// Which members of a description travel is each member's own fact, said in its contract: one that does not travel
/// arrives under any law, and a law that names a group of values reaches the members of that group alone.
@MainActor
final class MemberMotionTests: XCTestCase {
    private let law = MotionLaw.eased(.milliseconds(300), curve: .linear)

    /// UNDER ONE LAW A SLIDER'S DESCRIBED VALUE TRAVELS AND ITS MAXIMUM ARRIVES: both are numbers with a half-way,
    /// and the thumb alone is animated there.
    func testADescribedValueTravelsAndItsMaximumArrives() {
        let (value, maximum) = (RangeElementContract.value.token, RangeElementContract.maximum.token)
        let renders = Renders()

        func slider(_ level: Double, of limit: Double) -> Node {
            Slider(level).maximum(limit).motionLaw(law).id("slider").node
        }

        renders.render(slider(0.2, of: 1))
        let patch = renders.render(slider(0.8, of: 2))

        XCTAssertEqual(patch.properties[value], .number(0.8))
        XCTAssertEqual(patch.describedMotions[value]?.law, law, "the thumb travels")
        XCTAssertEqual(patch.properties[maximum], .number(2))
        XCTAssertNil(patch.describedMotions[maximum], "the limit arrives")
    }

    /// A LAW NAMING TRANSFORMS REACHES A DESCRIBED SCALE, and the opacity changed beside it keeps the
    /// application's motion.
    func testADescribedScaleTakesTheLawNamingTransforms() {
        let scale = VisualElementContract.scale.token
        let renders = Renders()

        func panel(_ size: Double, _ opacity: Double) -> Node {
            ZStack { Text("x") }.scale(size).opacity(opacity).motionLaw(law, .transform).id("panel").node
        }

        renders.render(panel(1, 1))
        let patch = renders.render(panel(1.2, 0.5))

        XCTAssertEqual(patch.properties[scale], .number(1.2))
        XCTAssertEqual(patch.describedMotions[scale]?.law, law, "the scale is a transform")
        XCTAssertEqual(patch.describedMotions[.opacity]?.law, .standard, "the opacity is none")
    }
}
