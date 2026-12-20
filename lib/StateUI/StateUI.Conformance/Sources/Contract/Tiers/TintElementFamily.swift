// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `TintElementContract` on a host: a control wears the tint the tree gives it where the platform shows its accent,
/// and the tint the tree changes it to - on every element wearing the tier; an image draws an icon of the platform's
/// in it, read off the pixels it draws, and back in the words' color once it is taken away.
@_spi(Host) public enum TintElementFamily: ConformanceFamily {
    public static let name = "TintElement"

    public static var cases: [ConformanceCase] {
        Specimens.wearing(TintElementContract.self).filter { $0 != "Image" }.map {
            MemberCases.holds(TintElementContract.tint, on: $0, .red, then: .blue)
        } + [anIconIsDrawnInItsTint, aPictureOfItsOwnKeepsItsColors]
    }

    /// An image's picture of the application's keeps its own colors under a tint: the tint is an icon's alone.
    @MainActor
    static var aPictureOfItsOwnKeepsItsColors: ConformanceCase {
        ConformanceCase("Image.aPictureOfItsOwnKeepsItsColorsUnderATint", proves: [
            VerdictSubject(TintElementContract.tint, on: ImageContract.self),
        ]) { s in
            s.start {
                VStack {
                    Image(.bytes(ImageFamily.redPixels)).tint(Color(red: 0, green: 0, blue: 255)).id("image")
                }
                .alignment(horizontal: .start, vertical: .top)
            }
            let image = try s.element("image")
            var pixel: ShownColor?
            try s.settle {
                pixel = try s.color(of: image, at: Point(x: 2, y: 1))
                return pixel != nil
            }
            s.expect(pixel, shows: Color(red: 255, green: 0, blue: 0), "the red pixel from the encoded image")
        }
    }

    /// An image's icon of the platform's drawn in the tint the tree gives it, then in the one it changes it to, then,
    /// the tint taken away, in the words' color again - neither tint left on it.
    @MainActor
    static var anIconIsDrawnInItsTint: ConformanceCase {
        ConformanceCase("Image.anIconIsDrawnInItsTint", proves: [
            VerdictSubject(TintElementContract.tint, on: ImageContract.self),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let (red, blue) = (Color(red: 255, green: 0, blue: 0), Color(red: 0, green: 0, blue: 255))
            let tints: [Color?] = [red, blue, nil]
            let step = State(wrappedValue: 0)
            s.start {
                VStack {
                    let icon = Image(.add).contentMode(.fit).width(32).height(32).id("image")
                    tints[min(step.wrappedValue, 2)].map { icon.tint($0) } ?? icon
                    Button("Change") { step.wrappedValue += 1 }.id("change")
                }
                .alignment(horizontal: .start, vertical: .top)
            }
            let grid = stride(from: 1.0, to: 32, by: 1).flatMap { x in stride(from: 1.0, to: 32, by: 1).map { Point(x: x, y: $0) } }
            var ink: [ShownColor] = []
            func drawn(_ color: Color) -> Bool { ink.contains { $0.shows(color) } }
            @MainActor func waitForDrawing(_ ready: () -> Bool) throws {
                try s.settle {
                    ink = try s.colors(of: s.element("image"), at: grid).compactMap { $0 }
                    return !ink.isEmpty && ready()
                }
            }

            try waitForDrawing { drawn(red) }
            s.expect(drawn(red), true, "drawn in its tint")
            try s.perform(.activate, on: s.element("change"))
            try waitForDrawing { drawn(blue) && !drawn(red) }
            s.expect(drawn(blue), true, "in the tint it changes to")
            s.expect(drawn(red), false, "the first tint gone")
            try s.perform(.activate, on: s.element("change"))
            try waitForDrawing { !drawn(blue) && !drawn(red) }
            s.expect(drawn(blue) || drawn(red), false, "the tint taken away: neither left on it")
            s.expect(ink.isEmpty, false, "still drawn, in the words' color")
        }
    }
}
