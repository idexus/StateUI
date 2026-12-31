// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A color, from a hex number or read from text, and written as four bytes.
//
// The reader is StateUI's, so what a color may be is defined here rather
// than in the host: hex, in four lengths, checked below. A host that read
// colors for itself would have to reproduce that exactly or differ in
// silence.

import XCTest
@_spi(Host) @testable import StateUI

@MainActor
final class ColorTests: XCTestCase {
    // MARK: - A hex number

    /// The number's three bytes are red, green and blue, and the color is opaque.
    func testAHexNumberIsItsThreeChannels() {
        XCTAssertEqual(Color(hex: 0x512BD4).memberValue, .color(red: 0x51, green: 0x2B, blue: 0xD4, alpha: 255))
        XCTAssertEqual(Color(hex: 0xFF0000), Color.red)
    }

    /// How opaque a hex color is becomes its alpha, held to 0-1 - as `opacity(_:)` holds it.
    func testOpacityIsTheAlphaOfAHexNumber() {
        XCTAssertEqual(Color(hex: 0xFF0000, opacity: 0.5).memberValue, .color(red: 255, green: 0, blue: 0, alpha: 128))
        XCTAssertEqual(Color(hex: 0xFF0000, opacity: 0.5), Color.red.opacity(0.5))
        XCTAssertEqual(Color(hex: 0xFF0000, opacity: 2), Color.red)
        XCTAssertEqual(Color(hex: 0xFF0000, opacity: -1).memberValue, .color(red: 255, green: 0, blue: 0, alpha: 0))
        XCTAssertEqual(Color(hex: 0xFF0000, opacity: .nan).memberValue, .color(red: 255, green: 0, blue: 0, alpha: 0))
    }

    // MARK: - Reading text

    /// The four lengths hex is read in, and the shorthand doubling each digit.
    func testEveryLengthOfHexReadsTheSameColor() {
        XCTAssertEqual(Color(parsing: "#F00"), Color(parsing: "#FF0000"))
        XCTAssertEqual(Color(parsing: "#8F00"), Color(parsing: "#88FF0000"))
        XCTAssertEqual(Color(parsing: "#FF0000"), Color(parsing: "#FFFF0000"), "six digits are opaque")

        XCTAssertEqual(Color(parsing: "#80FF0000")?.memberValue,
                       .color(red: 255, green: 0, blue: 0, alpha: 128))
    }

    /// Alpha comes FIRST in the four- and eight-digit forms, which is what
    /// ARGB means - and it is the channel a wrong reading gets away with
    /// longest, since most colors are opaque.
    func testAlphaIsTheFirstChannelWrittenAndTheLastOneSent() {
        XCTAssertEqual(Color(parsing: "#40204060")?.memberValue,
                       .color(red: 0x20, green: 0x40, blue: 0x60, alpha: 0x40))
    }

    /// Case does not matter, and the `#` may be left off.
    func testHexIsReadInEitherCaseWithOrWithoutTheHash() {
        XCTAssertEqual(Color(parsing: "#ff0000"), Color.red)
        XCTAssertEqual(Color(parsing: "FF0000"), Color.red)
    }

    /// What is NOT hex is no color: the reader answers nil, and the data's own fallback stands.
    func testAnythingThatIsNotHexIsNotAColor() {
        XCTAssertNil(Color(parsing: "Red"), "a color NAME is Color.red, not a string")
        XCTAssertNil(Color(parsing: "#12345"))
        XCTAssertNil(Color(parsing: "#GGGGGG"))
        XCTAssertNil(Color(parsing: ""))
        XCTAssertNil(Color(parsing: "#123456789"))
        XCTAssertNil(Color(parsing: "rgb(255,0,0)"))
    }

    /// Equality is the COLOR, not its spelling - which is what stops two ways
    /// of writing one from reading as a change and being sent again.
    func testTwoSpellingsOfOneColorAreOneValue() {
        XCTAssertEqual(Color(hex: 0xFF0000), Color.red)
        XCTAssertEqual(Color(red: 255, green: 0, blue: 0), Color.red)
        XCTAssertEqual(Color(red: 255, green: 0, blue: 0, opacity: 1), Color.red)
        XCTAssertNotEqual(Color(red: 255, green: 0, blue: 0, opacity: 0.5), Color.red)
        XCTAssertEqual(Set([Color(hex: 0xFF0000), Color(red: 255, green: 0, blue: 0), Color.red]).count, 1,
                       "and hash alike")
    }

    /// A channel outside 0-255 is held to it rather than wrapping - which is
    /// what an Int argument makes possible in the first place.
    func testAChannelOutsideItsRangeIsHeldToIt() {
        XCTAssertEqual(Color(red: -20, green: 300, blue: 0), Color(hex: 0x00FF00))
    }

    // MARK: - What crosses

    /// A themed color crosses as ONE color: written, it is the pair, and
    /// the half in force is picked as the element wearing it is built - so
    /// a host never sees two. See Color.swift.
    func testAThemedColorCrossesAsTheHalfInForce() {
        let themed = Color(light: .white, dark: .black)

        XCTAssertEqual(
            themed.memberValue,
            .themed(light: Color.white.memberValue, dark: Color.black.memberValue))
        XCTAssertEqual(themed.memberValue.resolvingTheme(), Color.white.memberValue)

        withTheme(.dark) {
            XCTAssertEqual(themed.memberValue.resolvingTheme(), Color.black.memberValue)
        }
    }

    // MARK: - A color inside a drawing

    /// A drawing resizes as a view's transform does: one factor both ways, or across or down alone, each one
    /// scale record with the other way left at 1.
    func testADrawingScalesAsAViewsTransformDoes() {
        let drawn = Canvas {
            Draw.scale(2)
            Draw.scaleX(3)
            Draw.scaleY(0.5)
        }.node.properties[.drawing]
        let scale = Int32(DrawCommand.Kind.scale.rawValue)

        XCTAssertEqual(drawn, .values([
            .values([.enumeration(scale), .number(2), .number(2)]),
            .values([.enumeration(scale), .number(3), .number(1)]),
            .values([.enumeration(scale), .number(1), .number(0.5)]),
        ]))
    }

    /// A drawing is a list of RECORDS - one number for the canvas member, its
    /// arguments after it as the things they are - so a color in one crosses
    /// as the four bytes every other color crosses as, and the theme picks
    /// its half as the element holding the drawing is built.
    func testADrawingWritesEachColorAsItsFourChannels() {
        func drawn() -> MemberValue? {
            Canvas { Draw.fillColor(Color(light: Color(hex: 0x6495ED), dark: .black)) }
                .node.properties[.drawing]?.resolvingTheme()
        }

        // One record: the fillColor command's number, then the color itself.
        XCTAssertEqual(
            drawn(),
            .values([.values([
                .enumeration(0),
                .color(red: 0x64, green: 0x95, blue: 0xED, alpha: 0xFF),
            ])]))

        withTheme(.dark) {
            XCTAssertEqual(
                drawn(),
                .values([.values([
                    .enumeration(0),
                    .color(red: 0, green: 0, blue: 0, alpha: 0xFF),
                ])]))
        }
    }

    /// A color let through keeps its channels and scales its alpha, in both
    /// halves of a pair, held to the range a fraction has.
    func testAColorLetThroughScalesItsAlpha() {
        XCTAssertEqual(Color(hex: 0x512BD4).opacity(0.15), Color(hex: 0x512BD4, opacity: 0.15))
        XCTAssertEqual(Color(hex: 0xFFFFFF, opacity: 0.5).opacity(0.5), Color(hex: 0xFFFFFF, opacity: 0.25))
        XCTAssertEqual(
            Color(light: .white, dark: .black).opacity(0),
            Color(light: Color(hex: 0xFFFFFF, opacity: 0), dark: Color(hex: 0x000000, opacity: 0)))
        XCTAssertEqual(Color(hex: 0x512BD4).opacity(2), Color(hex: 0x512BD4))
    }

    /// A material crosses as itself and comes back so: a color as the color - so a color's channel writes a
    /// material - a gradient as its brush, a blur and glass with what stands in for them, a pair as its halves.
    func testAMaterialCrossesAsItselfWithWhatStandsInForIt() throws {
        XCTAssertEqual(Material.color(.tomato).memberValue, Color.tomato.memberValue, "a color's channel is a material's")
        XCTAssertEqual(Material.gradient(.solidColor(.tomato)), .color(.tomato), "a brush of one color is the color")

        let blur = Material.blur(.thin.tint(.indigo))
        XCTAssertEqual(Material(memberValue: blur.memberValue), blur)
        let parts = try XCTUnwrap(blur.memberValue.values)
        XCTAssertEqual(parts.first, .enumeration(4))
        XCTAssertEqual(parts[3], Blur.Thickness.thin.standIn.memberValue)
        XCTAssertTrue(parts[3].isThemed, "the stand-in follows the theme")

        let glass = Material.glass(.clear.tint(Color(hex: 0x512BD4)).isInteractive(true))
        XCTAssertEqual(Material(memberValue: glass.memberValue), glass)
        let glassParts = try XCTUnwrap(glass.memberValue.values)
        XCTAssertEqual(glassParts[4], Blur.Thickness.ultraThin.memberValue, "clear glass stands in as the thinnest blur")
        XCTAssertEqual(try XCTUnwrap(Material.glass(.regular).memberValue.values)[4], Blur.Thickness.regular.memberValue)

        let night = Material(light: nil, dark: .blur(.thick))
        XCTAssertEqual(night.memberValue, .themed(light: .nothing, dark: Material.blur(.thick).memberValue))
        XCTAssertEqual(Material(memberValue: night.memberValue), night)
        XCTAssertEqual(
            Material(light: .color(.white), dark: .color(.black)), .color(Color(light: .white, dark: .black)),
            "a pair of colors is the color pair")
        XCTAssertNil(Material(memberValue: .nothing))
    }

    /// The accent crosses as the system's color, let through as it was asked, and the differ resolves it to the
    /// accent in force - the host never meets it.
    func testTheAccentIsTheOneInForce() {
        let info = StandardEnvironment.application.info
        let before = info.accentColor
        defer { HostBoundary.setAccentColor(before) }
        HostBoundary.setAccentColor(Color(hex: 0x0A84FF))

        XCTAssertEqual(Color.accent.memberValue, .systemColor(0, alpha: 255))
        XCTAssertEqual(Color.accent.opacity(0.5).memberValue, .systemColor(0, alpha: 128))
        XCTAssertEqual(Color(memberValue: .systemColor(0, alpha: 128)), Color.accent.opacity(0.5))
        XCTAssertEqual(Color.accent.memberValue.resolvingTheme(), Color(hex: 0x0A84FF).memberValue)
        XCTAssertEqual(
            Color.accent.opacity(0.5).memberValue.resolvingTheme(), Color(hex: 0x0A84FF, opacity: 0.5).memberValue)
    }

    /// The accent as one half of a pair is the accent in force in that theme, not black; a pair handed as a half
    /// gives the half of that theme; and the pair reads back as itself.
    func testAPairKeepsTheAccentAndThePairsItIsMadeOf() {
        let info = StandardEnvironment.application.info
        let before = info.accentColor
        defer { HostBoundary.setAccentColor(before) }
        HostBoundary.setAccentColor(Color(hex: 0xFF0000))

        let accented = Color(light: .accent, dark: .white)
        XCTAssertEqual(accented.memberValue.resolvingTheme(), Color(hex: 0xFF0000).memberValue, "the accent in the light")
        withTheme(.dark) { XCTAssertEqual(accented.memberValue.resolvingTheme(), Color.white.memberValue) }
        XCTAssertEqual(Color(memberValue: accented.memberValue), accented, "and back")
        XCTAssertEqual(
            accented.opacity(0.5).memberValue.resolvingTheme(), Color(hex: 0xFF0000, opacity: 0.5).memberValue,
            "let through, still the accent")

        let surface = Color(light: .white, dark: .black)
        let nested = Color(light: .gray, dark: surface)
        withTheme(.dark) {
            XCTAssertEqual(nested.memberValue.resolvingTheme(), Color.black.memberValue, "a pair's dark half in the dark")
        }
    }

    /// The words color crosses as the system's color and the differ resolves it to the one the host stated for the
    /// theme in force - black and white until it states one; in a pair beside the accent each half is its own.
    func testTheWordsColorIsTheOneTheHostStatesForTheTheme() {
        let info = StandardEnvironment.application.info
        let before = (info.textColorLight, info.textColorDark, info.accentColor)
        defer { (info.textColorLight, info.textColorDark) = (before.0, before.1); HostBoundary.setAccentColor(before.2) }
        (info.textColorLight, info.textColorDark) = (nil, nil)

        XCTAssertEqual(Color.text.memberValue, .systemColor(1, alpha: 255))
        XCTAssertEqual(Color(memberValue: .systemColor(1, alpha: 128)), Color.text.opacity(0.5))
        XCTAssertEqual(Color.text.memberValue.resolvingTheme(), Color.black.memberValue, "black until stated")
        withTheme(.dark) { XCTAssertEqual(Color.text.memberValue.resolvingTheme(), Color.white.memberValue) }

        HostBoundary.setTextColor(Color(hex: 0x1C1B1F), for: .light)
        HostBoundary.setTextColor(Color(hex: 0xE6E1E5), for: .dark)
        XCTAssertEqual(Color.text.memberValue.resolvingTheme(), Color(hex: 0x1C1B1F).memberValue)
        XCTAssertEqual(Color.text.opacity(0.5).memberValue.resolvingTheme(), Color(hex: 0x1C1B1F, opacity: 0.5).memberValue)
        withTheme(.dark) { XCTAssertEqual(Color.text.memberValue.resolvingTheme(), Color(hex: 0xE6E1E5).memberValue) }

        HostBoundary.setAccentColor(Color(hex: 0xFF0000))
        let mixed = Color(light: .text, dark: .accent)
        XCTAssertEqual(mixed.memberValue.resolvingTheme(), Color(hex: 0x1C1B1F).memberValue, "the words in the light")
        withTheme(.dark) { XCTAssertEqual(mixed.memberValue.resolvingTheme(), Color(hex: 0xFF0000).memberValue) }
        XCTAssertEqual(Color(memberValue: mixed.memberValue), mixed, "and back")
        XCTAssertNil(Color(memberValue: .systemColor(9, alpha: 255)), "no such color of the system's")
    }
}
