// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
import XCTest

/// A surface is made of its background: what its initializer takes is the background's member, so `Surface(x)` and
/// `Surface().background(x)` write one member and a later `.background` value replaces a value - the one control
/// whose purpose value a modifier writes too, by design (`APISurfaceTests.testAPurposeValueHasOneRoad`). A surface made
/// of a state keeps showing the state: a carried value wins over one stated beside it.
/// Design: docs/design/views/bindings.md#the-purpose-value-is-the-initializers
@MainActor
final class SurfaceTests: XCTestCase {
    func testASurfaceIsMadeOfItsBackground() {
        let gradient = Brush.linearGradient([GradientStop(.cornflowerBlue, 0), GradientStop(.indigo, 1)])
        let made: [(Surface, Surface.Modified)] = [
            (Surface(.blue), Surface().background(.blue)),
            (Surface(Material.blur(.regular)), Surface().background(Material.blur(.regular))),
            (Surface(gradient), Surface().background(gradient)),
        ]
        for (initialized, modified) in made {
            let given = Renders().render(initialized.node).properties[.background]
            XCTAssertNotNil(given, "a surface says what it is made of")
            XCTAssertEqual(given, Renders().render(modified.node).properties[.background], "one member, two spellings")
        }
        XCTAssertEqual(
            Renders().render(Surface(.blue).background(.red).node).properties[.background],
            Material.color(.red).memberValue, "a later background replaces what the surface was made of")
    }

    func testASurfaceOfAStateCarriesItAsItsBackground() {
        let color = State(wrappedValue: Color.blue)
        let material = State(wrappedValue: Material.blur(.thin))
        XCTAssertEqual(
            Renders().render(Surface(color.projectedValue).node).driven?[.background],
            Renders().render(Surface().background(color.projectedValue).node).driven?[.background])
        XCTAssertEqual(
            Renders().render(Surface(material.projectedValue).node).driven?[.background],
            Renders().render(Surface().background(material.projectedValue).node).driven?[.background])
        XCTAssertNotNil(Renders().render(Surface(color.projectedValue).node).driven?[.background])
        XCTAssertNotNil(Renders().render(Surface(material.projectedValue).node).driven?[.background])
    }

    /// A surface made of a state keeps showing it under a background stated later: the carried value wins, and the
    /// stated one stands beneath it for where the state has none.
    func testASurfaceOfAStateKeepsItUnderABackgroundStatedLater() {
        let tint = State(wrappedValue: Color.blue)
        let rendered = Renders().render(Surface(tint.projectedValue).background(.red).node)
        XCTAssertNotNil(rendered.driven?[.background], "the state no longer carries the background")
        XCTAssertEqual(rendered.properties[.background], Material.color(.red).memberValue)
    }
}
