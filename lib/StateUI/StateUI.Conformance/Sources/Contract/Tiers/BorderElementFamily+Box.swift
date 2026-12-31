// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A layout's and a button's box read off its colors on every host: its fill, its outline in its color and width,
/// and the shape the outline follows. A button's own face may stand inside an outline, a layout's nothing.
/// Design: docs/design/host/conformance.md#a-drawing-read-by-its-colors
extension BorderElementFamily {
    /// The layouts, a spacer and a surface, whose box StateUI draws, and a button in either form - a toggle's too.
    static let drawnBoxes: Set<String> = buttons.union([
        "Surface", "Grid", "Stack", "Layout", "ScrollView", "Spacer", "ZStack",
    ])

    /// The buttons among them, whose own face may stand inside their outline: a button by its name and in each of
    /// its forms, and a toggle's button.
    static let buttons: Set<String> = Set(
        ["Button", "Toggle(button)"] + ButtonKind.allCases.map { Specimens.name(ButtonContract.kind, $0) })

    /// Whether `color`, inside `element`'s outline, is none of the outline: nothing at all in a layout, anything but
    /// the outline's red where a button's own face stands.
    static func bare(_ color: ShownColor?, inside element: String) -> Bool {
        buttons.contains(element) ? color?.shows(.red) != true : color == nil
    }

    /// The box cases of a layout.
    @MainActor
    static func boxCases(_ element: String) -> [ConformanceCase] {
        guard drawnBoxes.contains(element) else { return [] }
        return [
            boxOutlined(element), boxWidened(element), boxShaped(element), boxCapsuled(element),
        ]
    }

    /// A layout's box is filled in its background - a case of the VisualElement family, whose member it proves.
    @MainActor
    static func boxFilled(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).fillsItsBoxInItsBackground", proves: [
            VerdictSubject(BackgroundElementContract.background, on: element),
        ]) { s in
            s.start { VStack { Specimens.view(element, room + [Write(BackgroundElementContract.background, .color(.red))]) } }
            let layout = try s.specimen(element)
            try s.settle { try s.shows(.red, on: layout, at: Point(x: 30, y: 20)) }
            s.expect(try s.color(of: layout, at: Point(x: 30, y: 20)), shows: .red, "inside its box")
        }
    }

    /// A layout's box is outlined at its edge in its stroke, and nowhere inside.
    @MainActor
    static func boxOutlined(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).outlinesItsBoxInItsStroke", proves: [
            VerdictSubject(BorderElementContract.stroke, on: element),
        ]) { s in
            s.start { VStack { Specimens.view(element, room + outline(width: 2)) } }
            let layout = try s.specimen(element)
            try s.settle { try s.shows(.red, on: layout, at: Point(x: 1, y: 20)) }
            s.expect(try s.color(of: layout, at: Point(x: 1, y: 20)), shows: .red, "at its edge")
            s.expect(bare(try s.color(of: layout, at: Point(x: 30, y: 20)), inside: element), true, "nothing of it inside")
        }
    }

    /// A wider outline reaches further in from the box's edge.
    @MainActor
    static func boxWidened(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).outlinesItsBoxAsWideAsTheTreeSays", proves: [
            VerdictSubject(BorderElementContract.lineWidth, on: element),
        ], needs: [VerdictSubject(BorderElementContract.stroke, on: element), VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let wide = State(wrappedValue: false)
            s.start {
                VStack {
                    Specimens.view(element, room + outline(width: wide.wrappedValue ? 8 : 2))
                    Button("Widen") { wide.wrappedValue = true }.id("change")
                }
            }
            let layout = try s.specimen(element)
            let inward = Point(x: 5, y: 20)
            try s.settle { try s.shows(.red, on: layout, at: Point(x: 1, y: 20)) }
            s.expect(bare(try s.color(of: layout, at: inward), inside: element), true, "two wide stops short of it")

            try s.perform(.activate, on: s.element("change"))
            try s.settle { try s.shows(.red, on: layout, at: inward) }
            s.expect(try s.color(of: layout, at: inward), shows: .red, "eight wide reaches it")
        }
    }

    /// A wide box outlined as an ellipse leaves bare a point near its top that a rectangle's outline covers - and a
    /// capsule's too, whose top runs straight there: an oval, not a capsule, its outline drawn on its top.
    @MainActor
    static func boxShaped(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).outlinesItsBoxInItsShape", proves: [
            VerdictSubject(BorderElementContract.shape, on: element),
        ], needs: [VerdictSubject(BorderElementContract.stroke, on: element), VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let round = State(wrappedValue: false)
            s.start {
                VStack {
                    Specimens.view(element, outline(width: 4) + [
                        Write(VisualElementContract.width, 120), Write(VisualElementContract.height, 40),
                        Write(ViewContract.horizontalAlignment, HorizontalAlignment.start),
                        Write(BorderElementContract.shape, round.wrappedValue ? BoxShape.ellipse : .rectangle),
                    ])
                    Button("Round") { round.wrappedValue = true }.id("change")
                }
            }
            let layout = try s.specimen(element)
            let (corner, top) = (Point(x: 1, y: 1), Point(x: 25, y: 1))
            try s.settle { try s.shows(.red, on: layout, at: top) }
            s.expect(try s.color(of: layout, at: corner), shows: .red, "a rectangle's corner")
            s.expect(try s.color(of: layout, at: top), shows: .red, "and its top")

            try s.perform(.activate, on: s.element("change"))
            try s.settle { try s.color(of: layout, at: top) == nil }
            s.expect(try s.color(of: layout, at: corner), nil, "an ellipse leaves its corner bare")
            s.expect(try s.color(of: layout, at: top), nil, "and the top a capsule's would cover")
            s.expect(try s.color(of: layout, at: Point(x: 60, y: 1)), shows: .red, "its outline drawn on the oval's top")
        }
    }

    /// A box outlined as a capsule rounds its ends by half its shorter side at every size: 40 high, its top runs
    /// straight from 20 in; 100 high, its end reaches over the same point.
    @MainActor
    static func boxCapsuled(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).roundsItsEndsWholeAsACapsule", proves: [
            VerdictSubject(BorderElementContract.shape, on: element),
        ], needs: [VerdictSubject(BorderElementContract.stroke, on: element), VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let tall = State(wrappedValue: false)
            s.start {
                VStack {
                    Specimens.view(element, outline(width: 4) + [
                        Write(VisualElementContract.width, 120),
                        Write(VisualElementContract.height, tall.wrappedValue ? 100 : 40),
                        Write(ViewContract.horizontalAlignment, HorizontalAlignment.start),
                        Write(BorderElementContract.shape, BoxShape.capsule),
                    ])
                    Button("Grow") { tall.wrappedValue = true }.id("change")
                }
            }
            let layout = try s.specimen(element)
            let top = Point(x: 25, y: 1)
            try s.settle { try s.shows(.red, on: layout, at: top) }
            s.expect(try s.color(of: layout, at: top), shows: .red, "40 high, its top runs straight there")
            s.expect(try s.color(of: layout, at: Point(x: 1, y: 1)), nil, "its corner left bare")

            try s.perform(.activate, on: s.element("change"))
            try s.settle { try s.color(of: layout, at: top) == nil }
            s.expect(try s.color(of: layout, at: top), nil, "100 high, its end reaches over it")
        }
    }

    /// An outline in red, `width` wide.
    @MainActor
    private static func outline(width: Double) -> [any Worn] {
        [Write(BorderElementContract.stroke, Brush.solidColor(.red)), Write(BorderElementContract.lineWidth, width)]
    }
}
