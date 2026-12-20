// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// A fill, a box's corners and outline, and a shape's lines, as every host reads what the tree sends.
@MainActor
final class DrawingRulesTests: XCTestCase {
    private let red = Color(red: 255, green: 0, blue: 0).memberValue
    private let blue = Color(red: 0, green: 0, blue: 255).memberValue

    /// A transparent pixel proves an empty canvas only inside the current drawable area.
    func testACanvasNeedsEveryPointInsideItsDrawing() {
        let frame = DrawingFrame(width: 1.5, height: 1)
        let canvas = CanvasContract.nodeType
        let points = [Point.zero, Point(x: 1, y: 0)]
        let pixels: [UInt8] = [127, 0, 0, 127, 128, 64, 0, 128]
        pixels.withUnsafeBytes { bytes in
            XCTAssertEqual(frame.colors(of: canvas, at: points, rgba: bytes), [nil, Color(red: 255, green: 127, blue: 0)])
            for outside in [Point(x: -0.1, y: 0), Point(x: 1.5, y: 0), Point(x: 1, y: 1)] {
                XCTAssertNil(frame.colors(of: canvas, at: points + [outside], rgba: bytes))
                XCTAssertEqual(frame.colors(of: ImageContract.nodeType, at: [outside], rgba: bytes), [nil])
            }
            XCTAssertNil(frame.colors(of: canvas, at: points, rgba: UnsafeRawBufferPointer(rebasing: bytes.dropLast())))
        }
    }

    /// A bare color is one color; a gradient's stops stand between 0 and 1, and it runs top to bottom where it
    /// gives no geometry; its first color is what a line of one color draws.
    func testABrushIsReadAsTheTreeSendsIt() {
        XCTAssertEqual(HostBrush(red), .solid(red))
        XCTAssertEqual(HostBrush(nil), .none)
        let gradient = HostBrush(.values([.enumeration(2), .numbers([]), .number(-1), red, .number(2), blue]))
        XCTAssertEqual(gradient, .linear(
            from: Point(x: 0, y: 0), to: Point(x: 0, y: 1),
            stops: [HostBrush.Stop(offset: 0, color: red), HostBrush.Stop(offset: 1, color: blue)]))
        XCTAssertEqual(gradient.firstColor, red)
        XCTAssertTrue(gradient.isGradient)
        XCTAssertFalse(HostBrush(red).isGradient)
        XCTAssertFalse(HostBrush(nil).isGradient)
    }

    /// One color of which nothing shows is clear - a clear bar; one that shows a breath of itself, a gradient
    /// and nothing at all are not.
    func testAColorNothingOfWhichShowsIsClear() {
        XCTAssertTrue(HostBrush(Color.transparent.memberValue).isClear)
        XCTAssertFalse(HostBrush(Color(red: 0, green: 0, blue: 0, opacity: 5.0 / 255).memberValue).isClear)
        XCTAssertFalse(HostBrush(red).isClear)
        XCTAssertFalse(HostBrush(nil).isClear, "nothing said is the platform's own, not clear")
        let fading = HostBrush(.values([.enumeration(2), .numbers([]), .number(0), Color.transparent.memberValue,
                                        .number(1), blue]))
        XCTAssertFalse(fading.isClear)
    }

    /// A material is read as what paints it, the blur behind it, its glass and the color standing in for the
    /// blur: a color is its paint alone, a blur its tint over its thickness, glass the blur as clear as it is.
    @MainActor
    func testAMaterialIsReadWithWhatStandsInForIt() throws {
        XCTAssertEqual(HostMaterial(red).paint, red)
        XCTAssertNil(HostMaterial(red).blur)
        XCTAssertTrue(HostMaterial(nil).isEmpty)
        XCTAssertTrue(HostMaterial(.nothing).isEmpty)

        let thin = HostMaterial(Material.blur(.thin.tint(Color(red: 0, green: 0, blue: 255))).memberValue.resolvingTheme())
        XCTAssertEqual(thin.blur, .thin)
        XCTAssertEqual(thin.paint, blue)
        XCTAssertNil(thin.glass)
        XCTAssertEqual(thin.standIn, Blur.Thickness.thin.standIn.memberValue.resolvingTheme())

        let clear = HostMaterial(Material.glass(.clear.isInteractive(true)).memberValue.resolvingTheme())
        XCTAssertEqual(clear.glass, HostMaterial.Glass(isClear: true, isInteractive: true))
        XCTAssertEqual(clear.blur, .ultraThin, "clear glass stands in as the thinnest blur")
        XCTAssertNil(clear.paint)
    }

    /// Glass taken for the blur standing in for it keeps its tint and its stand-in, as the tree's own reading of it
    /// does; any other material is itself.
    @MainActor
    func testGlassStandsInAsItsBlur() throws {
        let glass = Material.glass(.clear.tint(Color(red: 0, green: 0, blue: 255)))
        let blur = HostMaterial(glass.memberValue.resolvingTheme()).withoutGlass

        XCTAssertNil(blur.glass)
        XCTAssertEqual(blur.blur, .ultraThin)
        XCTAssertEqual(blur.paint, blue)
        XCTAssertEqual(blur, HostMaterial(glass.withoutGlass.memberValue.resolvingTheme()))
        XCTAssertEqual(HostMaterial(red).withoutGlass, HostMaterial(red))
    }

    /// A host that blurs nothing paints the paint laid over the stand-in: a color with an alpha tints it, an
    /// opaque one covers it, and no paint leaves the stand-in alone.
    @MainActor
    func testThePaintLiesOverTheStandIn() throws {
        let white = MemberValue.color(red: 255, green: 255, blue: 255, alpha: 128)
        let tinted = { (tint: MemberValue) in
            HostMaterial(.values([.enumeration(4), Blur.Thickness.thin.memberValue, tint, white])).painted
        }
        XCTAssertEqual(tinted(.nothing), white)
        XCTAssertEqual(tinted(red), red, "an opaque tint covers the stand-in")
        XCTAssertEqual(
            tinted(.color(red: 255, green: 0, blue: 0, alpha: 128)), .color(red: 255, green: 85, blue: 85, alpha: 192),
            "half red over half white")
        XCTAssertEqual(HostMaterial(red).painted, red, "a color paints itself")
    }

    /// A material read through its member comes encoded again, its pairs with it: the half of the theme in force
    /// is read - the stand-in's, the material's own.
    @MainActor
    func testAPairIsTheHalfOfTheThemeInForce() throws {
        guard case .themed(let light, let dark) = Blur.Thickness.thin.standIn.memberValue else {
            return XCTFail("a blur's stand-in is a pair")
        }
        XCTAssertEqual(HostMaterial(Material.blur(.thin).memberValue).standIn,
            HostTheme.current == .dark ? dark : light)
        let night = HostMaterial(Material(light: nil, dark: .blur(.thick)).memberValue)
        XCTAssertEqual(night.isEmpty, HostTheme.current != .dark, "a nil half is the platform's own")
    }

    /// A gradient of one stop paints its one color; of none, nothing - on every host, whatever its toolkit makes of
    /// a gradient that short.
    func testAGradientOfOneStopIsItsColor() {
        XCTAssertEqual(HostBrush(.values([.enumeration(2), .numbers([0, 0, 1, 1]), .number(0.5), red])), .solid(red))
        XCTAssertEqual(HostBrush(.values([.enumeration(3), .numbers([]), .number(1), blue])), .solid(blue))
        XCTAssertEqual(HostBrush(.values([.enumeration(2), .numbers([0, 0, 1, 1])])), .none)
    }

    /// A gradient's stops stand in the order of their offsets, whatever order the tree wrote them in - stops at one
    /// offset in the order written - and a stop at an offset that is no number stands nowhere: every toolkit is
    /// handed them in order, and paints them alike.
    func testAGradientsStopsStandInTheOrderOfTheirOffsets() {
        let green = Color(red: 0, green: 255, blue: 0).memberValue
        let brush = HostBrush(.values([
            .enumeration(2), .numbers([]), .number(1), blue, .number(0.5), green, .number(.nan), red, .number(0), red,
            .number(0.5), blue,
        ]))
        XCTAssertEqual(brush, .linear(from: Point(x: 0, y: 0), to: Point(x: 0, y: 1), stops: [
            HostBrush.Stop(offset: 0, color: red), HostBrush.Stop(offset: 0.5, color: green),
            HostBrush.Stop(offset: 0.5, color: blue), HostBrush.Stop(offset: 1, color: blue),
        ]))
        XCTAssertEqual(brush.firstColor, red, "the stop at the start")
    }

    /// A radial gradient runs out from its center to its radius, in fractions of what it paints, and from the
    /// middle to the edge where it gives no geometry.
    func testARadialGradientIsReadFromItsCenterToItsRadius() {
        let stops = [HostBrush.Stop(offset: 0, color: red), HostBrush.Stop(offset: 1, color: blue)]
        let authored = Brush.radialGradient(
            [GradientStop(Color(red: 255, green: 0, blue: 0), 0), GradientStop(Color(red: 0, green: 0, blue: 255), 1)],
            center: Point(x: 0.25, y: 0.75), radius: 0.4)

        let brush = HostBrush(authored.memberValue)
        XCTAssertEqual(brush, .radial(center: Point(x: 0.25, y: 0.75), radius: 0.4, stops: stops))
        XCTAssertEqual(brush.firstColor, red)
        XCTAssertEqual(
            HostBrush(.values([.enumeration(3), .numbers([]), .number(0), red, .number(1), blue])),
            .radial(center: Point(x: 0.5, y: 0.5), radius: 0.5, stops: stops))
    }

    /// A radial gradient is a circle: its radius is its fraction of the larger side, whichever side that is.
    func testARadialGradientReachesAsFarAcrossAsDown() {
        XCTAssertEqual(HostBrush.reach(of: 0.5, width: 200, height: 100), 100)
        XCTAssertEqual(HostBrush.reach(of: 0.5, width: 100, height: 200), 100)
        XCTAssertEqual(HostBrush.reach(of: 0.25, width: 80, height: 80), 20)
    }

    /// A color crosses to a relay as one number, alpha highest; what is no color gives none.
    func testAColorIsOneARGBNumber() {
        XCTAssertEqual(Color(red: 0x12, green: 0x34, blue: 0x56, opacity: 120.0 / 255).memberValue.argb, 0x7812_3456)
        XCTAssertNil(MemberValue.number(1).argb)
    }

    func testLogicalRadiiAreResolvedOnceForThePhysicalPath() {
        let logical = CornerRadius.corners(topStart: 1, topEnd: 2, bottomStart: 3, bottomEnd: 4)
        XCTAssertEqual(logical.memberValue, .numbers([1, 2, 3, 4]))
        XCTAssertEqual(CornerRadius(memberValue: logical.memberValue), logical)
        XCTAssertEqual(BoxArithmetic.clockwise(logical, direction: .leftToRight), [1, 2, 4, 3])
        XCTAssertEqual(BoxArithmetic.clockwise(logical, direction: .rightToLeft), [2, 1, 3, 4])
        XCTAssertEqual(BoxArithmetic.clockwise(.uniform(7), direction: .rightToLeft), [7, 7, 7, 7])
    }

    /// Corners stand clockwise from the top left, never below nothing, and each is round, no more than half the
    /// shorter side: a radius past half the height rounds a wide box's ends whole, a capsule.
    func testABoxsCornersStandClockwiseAndFitTheirRoom() {
        XCTAssertEqual(BoxArithmetic.clockwise(.corners(topStart: 1, topEnd: 2, bottomStart: 3, bottomEnd: -4)),
                       [1, 2, 0, 3])
        XCTAssertEqual(BoxArithmetic.clockwise(nil), [0, 0, 0, 0])
        XCTAssertEqual(BoxArithmetic.fitted(30, width: 100, height: 20), 10, "a capsule, not an oval")
        XCTAssertEqual(BoxArithmetic.fitted(6, width: 100, height: 20), 6)
    }

    /// A capsule's corners fit any room - a wide one's, a tall one's, a large one's in a display's pixels - to half
    /// its shorter side.
    func testACapsulesCornersFitHalfTheShorterSideOfAnyRoom() {
        for (width, height) in [(120.0, 32.0), (30.0, 80.0), (40.0, 40.0), (12_000.0, 9_000.0)] {
            for density in [1.0, 2.0, 3.0] {
                let radii = BoxArithmetic.clockwise(BoxArithmetic.capsule).map {
                    BoxArithmetic.fitted($0 * density, width: width * density, height: height * density)
                }
                XCTAssertEqual(radii, Array(repeating: min(width, height) / 2 * density, count: 4), "\(width) x \(height)")
            }
        }
    }

    /// A box's corners round by none for a rectangle, by a rounded one's radius as far as the room holds it, and by
    /// half the shorter side for a capsule at every size; an oval has none - it is no capsule.
    func testAnOutlineRoundsItsCornersByItsRoom() {
        XCTAssertEqual(BoxArithmetic.cornerRadius(of: .rectangle, width: 100, height: 20), 0)
        XCTAssertEqual(BoxArithmetic.cornerRadius(of: .roundedRectangle(30), width: 100, height: 20), 10)
        XCTAssertEqual(BoxArithmetic.cornerRadius(of: .roundedRectangle(6), width: 100, height: 20), 6)
        XCTAssertEqual(BoxArithmetic.cornerRadius(of: .capsule, width: 100, height: 20), 10)
        XCTAssertEqual(BoxArithmetic.cornerRadius(of: .capsule, width: 100, height: 60), 30, "it follows the size")
        XCTAssertEqual(BoxArithmetic.cornerRadius(of: .capsule, width: 30, height: 80), 15, "a tall one's ends")
        XCTAssertEqual(BoxArithmetic.cornerRadius(of: .ellipse, width: 100, height: 20), 0, "an oval, no capsule")
    }

    /// An outline is a rounded rectangle, its corners clockwise from the top left, as far as it rounds them - a
    /// circle's half its side - and an oval of two lengths none at all.
    func testAnOutlineIsTheRoundedRectangleItRounds() {
        XCTAssertEqual(BoxArithmetic.roundedCorners(of: .rectangle, width: 100, height: 20), [0, 0, 0, 0])
        XCTAssertEqual(
            BoxArithmetic.roundedCorners(of: .roundedRectangle(30), width: 100, height: 20), [10, 10, 10, 10])
        XCTAssertEqual(BoxArithmetic.roundedCorners(of: .capsule, width: 30, height: 80), [15, 15, 15, 15])
        XCTAssertEqual(BoxArithmetic.roundedCorners(of: .ellipse, width: 64, height: 64), [32, 32, 32, 32], "a circle")
        XCTAssertNil(BoxArithmetic.roundedCorners(of: .ellipse, width: 96, height: 48), "an oval of two lengths")
    }

    /// An outline is a rectangle where the tree asks none, a rounded one's radius never below nothing; it is drawn
    /// one wide where the tree gives a color and no width, and not at all without a color.
    func testAnOutlineIsReadAsTheTreeSendsIt() {
        XCTAssertEqual(BoxArithmetic.outline(nil), .rectangle)
        XCTAssertEqual(BoxArithmetic.outline(.values([.enumeration(1), .number(-3)])), .roundedRectangle(0))
        XCTAssertEqual(BoxArithmetic.outline(.values([.enumeration(2)])), .ellipse)
        XCTAssertEqual(BoxArithmetic.outline(.values([.enumeration(3)])), .capsule)
        XCTAssertEqual(BoxArithmetic.outlineWidth(stroke: red, width: nil), 1)
        XCTAssertEqual(BoxArithmetic.outlineWidth(stroke: nil, width: 4), 0)
        XCTAssertEqual(BoxArithmetic.outlineWidth(stroke: red, width: -2), 0)
    }

    /// The platform's own outline - a theme's frame around a button - stands where the tree says neither a color nor
    /// a width of nought for one; a width of nought draws none at all, the platform's own neither.
    func testANoughtWidthTakesThePlatformsOwnOutlineAway() {
        let red = Color.red.memberValue
        XCTAssertTrue(BoxArithmetic.keepsPlatformOutline(stroke: nil, width: nil), "nothing said: the platform's own")
        XCTAssertTrue(BoxArithmetic.keepsPlatformOutline(stroke: nil, width: 3), "a width with no color: the platform's own")
        XCTAssertFalse(BoxArithmetic.keepsPlatformOutline(stroke: nil, width: 0), "a width of nought: none at all")
        XCTAssertFalse(BoxArithmetic.keepsPlatformOutline(stroke: nil, width: -1), "nor one below nothing")
        XCTAssertFalse(BoxArithmetic.keepsPlatformOutline(stroke: red, width: nil), "a color: the tree's own")
        XCTAssertEqual(BoxArithmetic.outlineWidth(stroke: nil, width: 0), 0, "and it is drawn nought wide")
    }

    /// Points are joined by lines, closed where the shape is, a point that is no number left out; dashes are
    /// stroke widths long.
    func testAShapesLinesAreItsPointsJoined() {
        let points = [Point(x: 0, y: 0), Point(x: .nan, y: 1), Point(x: 10, y: 5)]
        XCTAssertEqual(
            ShapeArithmetic.curves(through: points, closed: true),
            [.move(Point(x: 0, y: 0)), .line(Point(x: 10, y: 5)), .close])
        XCTAssertEqual(ShapeArithmetic.curves(through: [], closed: false), [])
        XCTAssertEqual(ShapeArithmetic.dashLengths([2, -1], lineWidth: 3), [6, 0])
        XCTAssertEqual(ShapeArithmetic.lineWidth(.infinity), 0)
    }

    /// Words on a dark band are light, on a light band dark; a value that is no color decides nothing.
    func testWordsOnABandAreLightOnADarkOne() {
        XCTAssertEqual(BandTextColor.light(on: .color(red: 0, green: 0, blue: 128, alpha: 255)), true, "navy")
        XCTAssertEqual(BandTextColor.light(on: .color(red: 255, green: 0, blue: 0, alpha: 255)), true, "red")
        XCTAssertEqual(BandTextColor.light(on: .color(red: 255, green: 255, blue: 0, alpha: 255)), false, "yellow")
        XCTAssertEqual(BandTextColor.light(on: .color(red: 240, green: 240, blue: 240, alpha: 255)), false,
            "light gray")
        XCTAssertNil(BandTextColor.light(on: .number(1)))
    }

    /// A line's gradient as CSS draws it over a box: the angle of its two points in the box's pixels, clockwise from
    /// up, and each stop where its stripe meets CSS's own line through the middle; points that meet, CSS's own
    /// line down with the stops where they stand.
    func testALinesGradientStandsOnCSSsLine() {
        let stops = [HostBrush.Stop(offset: 0, color: red), HostBrush.Stop(offset: 1, color: blue)]
        let across = CSSGradientLine(from: Point(x: 0, y: 0), to: Point(x: 1, y: 0), stops: stops, width: 400, height: 50)
        XCTAssertEqual(across.angle, 90)
        XCTAssertEqual(across.places, [0, 1])

        let middle = CSSGradientLine(from: Point(x: 0.25, y: 0), to: Point(x: 0.75, y: 0), stops: stops, width: 400, height: 50)
        XCTAssertEqual(middle.places, [0.25, 0.75], "the stripes between the points, the colors held past them")

        let corner = CSSGradientLine(from: Point(x: 0, y: 0), to: Point(x: 1, y: 1), stops: stops, width: 200, height: 100)
        XCTAssertEqual(corner.angle ?? 0, 116.565, accuracy: 0.001, "square to the stripes in pixels, not fractions")
        XCTAssertEqual(corner.places[0], 0, accuracy: 1e-9)
        XCTAssertEqual(corner.places[1], 1, accuracy: 1e-9)

        let none = CSSGradientLine(from: Point(x: 0.5, y: 0.5), to: Point(x: 0.5, y: 0.5), stops: stops, width: 200, height: 100)
        XCTAssertNil(none.angle)
        XCTAssertEqual(none.places, [0, 1])
    }

    /// A gradient's band is as dark as its stops' luminance on the whole: purple to orange is dark, white to
    /// yellow light, whichever way the gradient runs.
    func testAGradientsBandIsAsDarkAsItsStops() {
        func gradient(_ colors: [Color], radial: Bool = false) -> MemberValue {
            let stops = colors.enumerated().map { GradientStop($0.element, Double($0.offset) / Double(colors.count - 1)) }
            return Material.gradient(radial ? .radialGradient(stops) : .linearGradient(stops, to: Point(x: 1, y: 0)))
                .memberValue
        }
        XCTAssertEqual(BandTextColor.light(on: gradient([.purple, .orange])), true)
        XCTAssertEqual(BandTextColor.light(on: gradient([.white, .yellow])), false)
        XCTAssertEqual(BandTextColor.light(on: gradient([.navy, .white, .navy], radial: true)), true)
        XCTAssertEqual(BandTextColor.color(on: gradient([.purple, .orange]), written: nil),
            .color(red: 255, green: 255, blue: 255, alpha: 255))
    }

    /// Words on a band take the color written for them, else white on a dark band and black on a light one; with
    /// no color written and no band, the host's own.
    func testWordsOnABandTakeTheColorWrittenElseTheBands() {
        let navy = MemberValue.color(red: 0, green: 0, blue: 128, alpha: 255)
        let yellow = MemberValue.color(red: 255, green: 230, blue: 0, alpha: 255)
        let red = MemberValue.color(red: 255, green: 0, blue: 0, alpha: 255)
        XCTAssertEqual(BandTextColor.color(on: navy, written: nil), .color(red: 255, green: 255, blue: 255, alpha: 255))
        XCTAssertEqual(BandTextColor.color(on: yellow, written: nil), .color(red: 0, green: 0, blue: 0, alpha: 255))
        XCTAssertEqual(BandTextColor.color(on: navy, written: red), red)
        XCTAssertEqual(BandTextColor.color(on: nil, written: red), red)
        XCTAssertNil(BandTextColor.color(on: nil, written: nil))
    }

    /// A view's own move, turn and scale drawn under a placing run's: the move turned and scaled by the run's, the
    /// turns added and the scales multiplied, about the center; with no run, the view's own.
    func testAPlacedChildIsDrawnUnderItsRunsTransform() {
        let own = HostDrawingTransform(translationX: 10, rotation: 15, scaleX: 2, scaleY: 2, pivotX: 0, pivotY: 1)
        let run = HostDrawingTransform(translationX: 100, translationY: 50, rotation: 90, scaleX: 3, scaleY: 3)
        let drawn = own.under(run)

        XCTAssertEqual(drawn.translationX, 100, accuracy: 1e-9)
        XCTAssertEqual(drawn.translationY, 50 + 30, accuracy: 1e-9, "the move turned a quarter and made three times")
        XCTAssertEqual(drawn.rotation, 105, accuracy: 1e-9)
        XCTAssertEqual(drawn.scaleX, 6, accuracy: 1e-9)
        XCTAssertEqual(drawn.scaleY, 6, accuracy: 1e-9)
        XCTAssertEqual(drawn.pivotX, 0.5)
        XCTAssertEqual(drawn.pivotY, 0.5, "about the center")
        XCTAssertEqual(own.under(nil), own)
    }

    /// A button stands in its platform's own face where the tree paints it neither a background nor an outline, and
    /// in the box the tree paints else; a toggle's button wears the platform's accent while on - its tint - on the
    /// platform's face alone, so a painted face keeps what the tree paints, on or off.
    func testAButtonsFaceIsThePlatformsWhereTheTreePaintsNone() {
        let red = Color(hex: 0xFF0000).memberValue
        let plain = ButtonFace(background: nil, stroke: nil)
        XCTAssertTrue(plain.isPlatforms)
        XCTAssertTrue(plain.wearsAccentWhileOn)
        for (background, stroke) in [(red, nil), (nil, red), (red, red), (Color.transparent.memberValue, nil)] {
            let painted = ButtonFace(background: background, stroke: stroke)
            XCTAssertFalse(painted.isPlatforms, "a face the tree paints")
            XCTAssertFalse(painted.wearsAccentWhileOn, "no accent over what the tree paints")
        }
    }

    /// A role draws where the tree draws nothing of its own: the main action fills in the accent, a destructive
    /// one's words stand in the critical color, the way out, an ordinary action and no role stand plain - and what
    /// the tree states wins.
    func testARoleDrawsWhereTheTreeDrawsNothing() {
        XCTAssertEqual(ButtonRoleLook(.primary, fills: false, colorsWords: false).fillsInAccent, true)
        XCTAssertEqual(ButtonRoleLook(.primary, fills: true, colorsWords: false).fillsInAccent, false, "a fill stated")
        XCTAssertEqual(ButtonRoleLook(.destructive, fills: false, colorsWords: false).wordsInCritical, true)
        XCTAssertEqual(
            ButtonRoleLook(.destructive, fills: false, colorsWords: true).wordsInCritical, false, "a color stated")
        XCTAssertEqual(ButtonRoleLook(.destructive, fills: false, colorsWords: false).fillsInAccent, false)
        for role in [ButtonRole.cancel, .normal, nil] {
            let look = ButtonRoleLook(role, fills: false, colorsWords: false)
            XCTAssertFalse(look.fillsInAccent || look.wordsInCritical, "\(String(describing: role)) stands plain")
        }
    }
}
