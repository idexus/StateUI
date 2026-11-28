// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A brush, as the typed shape it crosses in.
//
// The kind first, as the number both sides spell, then what that kind is made
// of - see Brush.swift.

import XCTest
@_spi(Host) @testable import StateUI

@MainActor
final class BrushTests: XCTestCase {
    /// One color, and no geometry to speak of.
    func testASolidBrushIsItsKindAndItsColor() {
        XCTAssertEqual(
            Brush.solidColor(.tomato).memberValue,
            .values([.enumeration(1), Color.tomato.memberValue]))
    }

    /// The two points, then the stops - an offset and a color, over and over.
    func testALinearGradientCarriesItsPointsThenItsStops() {
        let brush = Brush.linearGradient(
            [GradientStop(.gold, 0), GradientStop(.tomato, 1)],
            from: Point(x: 0, y: 0),
            to: Point(x: 1, y: 0.5))

        XCTAssertEqual(brush.memberValue, .values([
            .enumeration(2),
            .numbers([0, 0, 1, 0.5]),
            .number(0), Color.gold.memberValue,
            .number(1), Color.tomato.memberValue,
        ]))
    }

    /// A gradient whose END POINT alone moves is a change like any other: the
    /// brush is one value, so the patch carries it whole.
    func testMovingOnlyTheEndPointSendsTheBrushAgain() {
        let renders = Renders()

        func tree(diagonal: Bool) -> Node {
            Rectangle()
                .fill(.linearGradient(
                    [GradientStop(.gold, 0), GradientStop(.tomato, 1)],
                    from: Point(x: 0, y: 0),
                    to: diagonal ? Point(x: 1, y: 1) : Point(x: 1, y: 0)))
                .node
                .built
        }

        renders.render(tree(diagonal: false))
        let patch = renders.render(tree(diagonal: true))

        XCTAssertEqual(patch.properties["fill"], .values([
            .enumeration(2),
            .numbers([0, 0, 1, 1]),
            .number(0), Color.gold.memberValue,
            .number(1), Color.tomato.memberValue,
        ]))
    }

    /// The center and the radius, then the same stops.
    func testARadialGradientCarriesItsCenterAndRadius() {
        let brush = Brush.radialGradient(
            [GradientStop(.white, 0.25)],
            center: Point(x: 0.3, y: 0.7),
            radius: 0.8)

        XCTAssertEqual(brush.memberValue, .values([
            .enumeration(3),
            .numbers([0.3, 0.7, 0.8]),
            .number(0.25), Color.white.memberValue,
        ]))
    }

    /// A stop written with a themed color holds its pair like any other, and
    /// the element wearing the brush is built with the half in force - so
    /// what crosses is one gradient, and a theme change builds that element
    /// again.
    func testAThemedStopPicksItsHalfLikeAnyOtherColor() {
        let brush = Brush.solidColor(Color(light: .white, dark: .black)).memberValue

        XCTAssertEqual(brush, .values([
            .enumeration(1), .themed(light: Color.white.memberValue, dark: Color.black.memberValue)]))
        XCTAssertEqual(brush.resolvingTheme(), .values([.enumeration(1), Color.white.memberValue]))

        withTheme(.dark) {
            XCTAssertEqual(brush.resolvingTheme(), .values([.enumeration(1), Color.black.memberValue]))
        }
    }
}
