// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// Where things stand as every host places them: a picture in its room, a layout's children traveling to their
/// places, a frame report's numbers, and which changes measure or arrange again.
@MainActor
final class PlacesRulesTests: XCTestCase {
    /// A picture's name stands for its file, and a PNG's for the SVG of its name after it.
    func testAPicturesNameStandsForItsFiles() {
        XCTAssertEqual(PictureArithmetic.files(for: "logo.PNG"), ["logo.PNG", "logo.svg"])
        XCTAssertEqual(PictureArithmetic.files(for: "logo.jpg"), ["logo.jpg"])
        // A host that draws no SVG finds its drawing, made three times over as the application is built.
        let drawn = PictureArithmetic.drawnFiles(for: "logo.png")
        XCTAssertEqual(drawn.map(\.file), ["logo.png", "logo@3x.png"])
        XCTAssertEqual(drawn.map(\.scale), [1, 3])
    }

    /// A DARK FILE'S NAME STANDS, AFTER ITS OWN FILES, FOR THE FILES OF THE NAME IT DARKENS - the two halves of one
    /// rule held together: what the tree asks for in the dark theme (`ImageSource.darkTwin`) ends in what it asks
    /// for in the light one, so a picture with no dark file is found in both.
    func testADarkFilesNameFallsBackToTheNameItDarkens() {
        for name in ["logo.png", "logo.jpg", "logo", "icons/logo.png", "photo.final.png"] {
            let dark = try? XCTUnwrap(ImageSource.darkTwin(of: name), name)
            let files = PictureArithmetic.files(for: dark ?? "")
            let plain = PictureArithmetic.files(for: name)
            XCTAssertEqual(Array(files.suffix(plain.count)), plain, "\(name): the dark name ends in the plain one's files")
            XCTAssertEqual(files.first, dark, "\(name): its own first")
            XCTAssertEqual(ImageSource.plain(ofTwin: dark ?? ""), name, "\(name): and back")
        }
        XCTAssertEqual(PictureArithmetic.files(for: "logo_dark.png"), ["logo_dark.png", "logo_dark.svg", "logo.png", "logo.svg"])
        XCTAssertEqual(ImageSource.darkTwin(of: "logo.png"), "logo_dark.png")
        XCTAssertEqual(ImageSource.darkTwin(of: "icons/logo.png"), "icons/logo_dark.png")
        XCTAssertEqual(ImageSource.darkTwin(of: "logo"), "logo_dark")
        // A dark file has no dark file of its own, and nothing has none of nothing: read back and written again in
        // the dark theme, a picture asks for the same file.
        XCTAssertNil(ImageSource.darkTwin(of: "logo_dark.png"))
        XCTAssertNil(ImageSource.darkTwin(of: ""))
        XCTAssertNil(ImageSource.plain(ofTwin: "_dark.png"), "a file named for the mark alone darkens nothing")
        XCTAssertNil(ImageSource.plain(ofTwin: "icons/_dark.png"))
        XCTAssertEqual(PictureArithmetic.drawnFiles(for: "logo_dark.png").map(\.file),
                       ["logo_dark.png", "logo_dark@3x.png", "logo.png", "logo@3x.png"])
    }

    /// A DARK FILE'S NAME WITH NO FILE OF ITS OWN IS THE PICTURE OF THE NAME IT DARKENS: one picture kept a file,
    /// whichever theme asked for it; a dark file the application holds - as a PNG, a drawing, or a drawing made as
    /// it is built - is its own.
    func testADarkNameWithNoFileStandsAsTheNameItDarkens() {
        let has = { (held: Set<String>) in { (file: String) in held.contains(file) } }
        XCTAssertEqual(PictureArithmetic.standing(for: "logo_dark.png", exists: has(["logo.png"])), "logo.png")
        XCTAssertEqual(PictureArithmetic.standing(for: "logo_dark.png", exists: has(["logo.png", "logo_dark.png"])), "logo_dark.png")
        XCTAssertEqual(PictureArithmetic.standing(for: "logo_dark.png", exists: has(["logo_dark.svg"])), "logo_dark.png")
        XCTAssertEqual(PictureArithmetic.standing(for: "logo_dark.png", drawn: true, exists: has(["logo_dark@3x.png"])), "logo_dark.png")
        XCTAssertEqual(PictureArithmetic.standing(for: "logo_dark.png", drawn: true, exists: has(["logo@3x.png", "logo_dark.svg"])), "logo.png",
                       "a host reading drawings made as it is built holds no SVG")
        XCTAssertEqual(PictureArithmetic.standing(for: "logo.png", exists: has([])), "logo.png", "a plain name is its own")
        XCTAssertEqual(HostPicture.file("logo_dark.png").standing(exists: has(["logo.png"])), .file("logo.png"))
        XCTAssertEqual(HostPicture.icon(.star).standing(exists: has([])), .icon(.star))
    }

    /// A picture fits in or covers its room with its proportions kept, stands at its own size, or is stretched -
    /// each but the last in the room's middle.
    func testAPictureStandsInItsRoomByItsAspect() {
        let picture = Size(width: 40, height: 20)
        let room = Size(width: 100, height: 100)
        XCTAssertEqual(PictureArithmetic.place(picture, in: room, aspect: .fit), Rect(x: 0, y: 25, width: 100, height: 50))
        XCTAssertEqual(PictureArithmetic.place(picture, in: room, aspect: .fill), Rect(x: -50, y: 0, width: 200, height: 100))
        XCTAssertEqual(PictureArithmetic.place(picture, in: room, aspect: .center), Rect(x: 30, y: 40, width: 40, height: 20))
        XCTAssertEqual(PictureArithmetic.place(picture, in: room, aspect: .stretch), Rect(x: 0, y: 0, width: 100, height: 100))
        XCTAssertEqual(
            PictureArithmetic.place(Size(width: 0, height: 0), in: room, aspect: .fit),
            Rect(x: 50, y: 50, width: 0, height: 0))
    }

    /// An icon whose glyphs keep to the middle of its canvas - 20 of 24 - is drawn larger about the
    /// square's middle, so that middle fills the square; a whole canvas, or a share that is none, stands in it.
    func testAnIconsLiveAreaFillsItsSquare() {
        let square = Rect(x: 10, y: 20, width: 30, height: 30)
        XCTAssertEqual(PictureArithmetic.canvas(filling: square, live: 0.75), Rect(x: 5, y: 15, width: 40, height: 40))
        let material = PictureArithmetic.canvas(filling: square, live: 20.0 / 24.0)
        XCTAssertEqual(material.x, 7, accuracy: 1e-9)
        XCTAssertEqual(material.width, 36, accuracy: 1e-9)
        for whole in [1.0, 0, -1, .nan, 2] {
            XCTAssertEqual(PictureArithmetic.canvas(filling: square, live: whole), square, "\(whole)")
        }
    }

    /// In a button's written square a platform icon's whole canvas stands about it, its live area filling it; any
    /// other picture stands in the square itself.
    func testOnlyAPlatformIconsCanvasStandsPastItsSquare() {
        let square = Rect(x: 0, y: 0, width: 30, height: 30)
        XCTAssertEqual(
            PictureArithmetic.iconCanvas(for: .icon(.info), in: square, live: 0.75), Rect(x: -5, y: -5, width: 40, height: 40))
        for other in [HostPicture.file("dot.png"), .bytes([1, 2, 3]), nil] {
            XCTAssertEqual(PictureArithmetic.iconCanvas(for: other, in: square, live: 0.75), square, "\(String(describing: other))")
        }
    }

    /// An image whose side is written draws an icon's canvas about the square the icon is fitted in, its live area
    /// filling it, as a button's written square does; an image at its picture's own size, and any other picture, in
    /// the square itself.
    func testAnImageWithAWrittenSideHoldsAnIconsLiveArea() {
        let square = Rect(x: 0, y: 5, width: 30, height: 30)
        XCTAssertEqual(
            PictureArithmetic.imageCanvas(for: .icon(.info), in: square, sideWritten: true, live: 0.75),
            Rect(x: -5, y: 0, width: 40, height: 40))
        XCTAssertEqual(PictureArithmetic.imageCanvas(for: .icon(.info), in: square, sideWritten: false, live: 0.75), square)
        XCTAssertEqual(PictureArithmetic.imageCanvas(for: .file("dot.png"), in: square, sideWritten: true, live: 0.75), square)
    }

    /// A vector picture is drawn at the size it shows at, in the display's pixels - the room's where it is
    /// stretched, sharp both ways - taken up to the next of four steps doubling its own size, then rounded up; at a
    /// step it is drawn at exactly that.
    func testAVectorPictureIsDrawnAtTheSizeItShowsAt() {
        let picture = Size(width: 20, height: 10)
        let room = Size(width: 30, height: 40)
        XCTAssertEqual(PictureArithmetic.vectorPixels(picture, in: room, aspect: .stretch, scale: 2),
                       Size(width: 68, height: 80), "each way its own step: 3.36 times across, 8 down")
        XCTAssertEqual(PictureArithmetic.vectorPixels(picture, in: room, aspect: .fit, scale: 1.5),
                       Size(width: 48, height: 24), "fitted, its proportions kept: 2.38 times either way")
        XCTAssertEqual(PictureArithmetic.vectorPixels(picture, in: Size(width: 40, height: 20), aspect: .fit, scale: 1),
                       Size(width: 40, height: 20), "twice its size is a step")
        XCTAssertEqual(PictureArithmetic.vectorPixels(picture, in: room, aspect: .center, scale: 1), picture,
                       "at its own size, its own")
    }

    /// A VECTOR PICTURE GROWING is drawn a few times on its way, never in every frame - a host standing a picture
    /// blank through each drawing, or drawing it on the UI thread, shows each one - and every drawing covers what it
    /// shows.
    func testAGrowingVectorPictureIsDrawnAFewTimes() {
        let picture = Size(width: 30, height: 40)
        var rasters = PictureRasters()
        var made = 0
        for side in stride(from: 100.0, through: 400, by: 1) {
            let room = Size(width: side, height: side)
            if let pixels = rasters.asks(for: PictureArithmetic.vectorPixels(picture, in: room, aspect: .fit,
                scale: 1)) {
                XCTAssertTrue(rasters.landed(pixels))
                made += 1
            }
            let shown = PictureArithmetic.place(picture, in: room, aspect: .fit)
            XCTAssertGreaterThanOrEqual(rasters.shown?.height ?? 0, shown.height.rounded(.up), "covers at \(side)")
            XCTAssertLessThanOrEqual(rasters.shown?.height ?? 0, shown.height * 1.19 + 1,
                "no more than a step at \(side)")
        }
        XCTAssertLessThanOrEqual(made, 9, "drawn \(made) times over a growth of four times")
    }

    /// A drawing on its way is asked again only for more pixels than it holds; one that lands is shown only while
    /// it is the one on its way, and one not made leaves the next asking free to draw again.
    func testAPictureShowsWhatItHoldsUntilTheDrawingOnItsWayLands() {
        var rasters = PictureRasters()
        let small = Size(width: 40, height: 40), large = Size(width: 80, height: 80)
        XCTAssertEqual(rasters.asks(for: small), small, "the first drawing")
        XCTAssertNil(rasters.asks(for: small), "on its way already")
        XCTAssertTrue(rasters.landed(small))
        XCTAssertNil(rasters.asks(for: Size(width: 30, height: 40)), "fewer pixels")

        XCTAssertEqual(rasters.asks(for: Size(width: 60, height: 60)), Size(width: 60, height: 60))
        XCTAssertEqual(rasters.asks(for: large), large, "grown past the one on its way")
        XCTAssertFalse(rasters.landed(Size(width: 60, height: 60)), "no longer the one on its way")
        XCTAssertEqual(rasters.shown, small, "what it held stays shown")
        XCTAssertTrue(rasters.landed(large))
        XCTAssertEqual(rasters.shown, large)

        XCTAssertNotNil(rasters.asks(for: Size(width: 90, height: 90)))
        rasters.lost(Size(width: 90, height: 90))
        XCTAssertEqual(rasters.asks(for: Size(width: 90, height: 90)), Size(width: 90, height: 90),
                       "asked again once the one on its way was not made")
    }

    /// A bar's or a tab's picture stands at the platform's icon height, as wide as its shape makes it, whatever size
    /// it is drawn at; one of no height stays as it is.
    func testABarsPictureStandsAtTheIconsHeight() {
        XCTAssertEqual(
            PictureArithmetic.glyph(Size(width: 96, height: 64), height: 24), Size(width: 36, height: 24))
        XCTAssertEqual(
            PictureArithmetic.glyph(Size(width: 10, height: 20), height: 24), Size(width: 12, height: 24))
        XCTAssertEqual(
            PictureArithmetic.glyph(Size(width: 5, height: 0), height: 24), Size(width: 5, height: 0))
    }

    /// A layout with no motion places its children at once; its first arrangement places them at once too; the
    /// arrangement after a patch sends them on their way.
    func testALayoutsChildrenTravelOnlyWhereAPatchSentThem() {
        let animator = Animator()
        let travelingLayouts = TravelingLayouts(animator: animator, now: { 0 }, reducesMotion: { false })
        travelingLayouts.applicationLaw = .spring(response: .milliseconds(240))
        let places = TravelingPlaces()
        let child = Placed()
        var values = LayoutValues()
        values.width = 10

        places.begin(width: 100, height: 100)
        places.place(
            child, mount: 1, at: Rect(x: 0, y: 0, width: 10, height: 10), values: values, natural: { _ in .zero },
            enter: nil)
        XCTAssertEqual(child.placedFrame, Rect(x: 0, y: 0, width: 10, height: 10), "no motion: at once")

        places.travelingLayouts = travelingLayouts
        places.begin(width: 100, height: 100)
        places.place(
            child, mount: 1, at: Rect(x: 0, y: 0, width: 10, height: 10), values: values, natural: { _ in .zero },
            enter: nil)
        places.patchArrived()
        places.begin(width: 100, height: 100)
        places.place(
            child, mount: 1, at: Rect(x: 50, y: 0, width: 10, height: 10), values: values, natural: { _ in .zero },
            enter: nil)
        XCTAssertTrue(animator.isMoving, "a patch's new place travels")
        XCTAssertEqual(child.placedFrame.x, 0, "and the child sets out from where it stood")
    }

    /// A frame report is the place in the parent, the corner in the window, and the corner from the content's.
    func testAFrameReportIsItsEightNumbers() {
        XCTAssertEqual(
            MountedElement.frameNumbers(
                place: Rect(x: 1, y: 2, width: 30, height: 40), corner: Point(x: 11, y: 52), content: Point(x: 0, y: 32)),
            [1, 2, 30, 40, 11, 52, 11, 20])
    }

    /// A view says where it stands once a layout placed it - StateUI's, or its toolkit's giving it a size - and
    /// never before: a view meets a display frame before the pass that places it.
    func testAViewSaysWhereItStandsOnlyOnceLaidOut() {
        XCTAssertFalse(MountedElement.isLaidOut(placed: false, width: 0, height: 0), "no layout placed it yet")
        XCTAssertTrue(MountedElement.isLaidOut(placed: true, width: 0, height: 0), "StateUI's layout placed it, empty")
        XCTAssertTrue(MountedElement.isLaidOut(placed: false, width: 40, height: 0), "the toolkit gave it a width")
        XCTAssertTrue(MountedElement.isLaidOut(placed: false, width: 0, height: 12), "or a height")
    }

    /// What only paints, places a cursor, reports a value or is read by assistive technology never asks for a new
    /// measure, on any host; what changes a size always does.
    func testOnlyWhatChangesASizeIsMeasuredAgain() {
        let drawn: Set<PropertyKey> = [
            .opacity, .background, .textColor, .placeholderColor, .tint, .isEnabled,
            .isOn, .value, RangeElementContract.minimum.token, RangeElementContract.maximum.token,
            DatePickerContract.minimum.token, DatePickerContract.maximum.token, .progress, .selection,
            ShapeContract.stroke.token, BorderElementContract.stroke.token, .fill, ShapeContract.lineWidth.token,
            BorderElementContract.lineWidth.token, .dash, .dashPhase, .lineCap, .lineJoin,
            .miterLimit, .shape, .cornerRadius, .geometryTransform, .barBackground, .barForegroundColor,
            .drawing, .scrollOffset, .clipsContent, .ignoresInput, .letsInputThrough,
        ]
        XCTAssertEqual(drawn.subtracting(MountedElement.unmeasuredProperties), [])
        XCTAssertEqual(
            MountedElement.unmeasuredProperties.intersection([
                .text, .fontSize, .fontFamily, .padding, VisualElementContract.width.token, .isVisible, .icon,
            ]),
            [])
    }

    /// WHAT A SIZE MOVING BY ITSELF PUSHES GOES WITH IT, THOUGH A PATCH CAME: a hand sizes a panel whose words say its
    /// width, and a place gliding after the finger is late on every frame. What moved further than the size did was sent
    /// by the patch and travels, as does all of the other side, and this one once the size stands - or once the pass it
    /// moved in is over.
    func testWhatASizeMovingByItselfPushesGoesWithIt() {
        let places = TravelingPlaces()
        let layouts = TravelingLayouts(animator: Animator(), now: { 0 }, reducesMotion: { false })
        places.travelingLayouts = layouts
        places.layoutMotion = HostLayoutMotion(law: .eased(.milliseconds(200), curve: .linear), lanes: .all)
        let (beside, answering, following) = (Placed(), Placed(), Placed())
        func arrange(_ place: Rect) -> [Rect] {
            places.patchArrived()
            places.begin(width: 400, height: 100)
            for (mount, (view, body)) in zip(UInt64(1)..., [
                (beside, nil), (answering, LayoutBody.onChange(response: .milliseconds(200))),
                (following, LayoutBody.followsLayout(response: .milliseconds(200))),
            ] as [(Placed, LayoutBody?)]) {
                var values = LayoutValues()
                values.body = body
                places.place(view, mount: mount, at: place, values: values, natural: { _ in .zero }, enter: nil)
            }
            return [beside, answering, following].map(\.placedFrame)
        }
        let first = Rect(x: 160, y: 0, width: 80, height: 20)
        XCTAssertEqual(arrange(first), [first, first, first])

        places.carry(Size(width: 10, height: 0), by: 9, in: 1)
        let carried = Rect(x: 170, y: 0, width: 70, height: 20)
        XCTAssertEqual(arrange(Rect(x: 170, y: 30, width: 70, height: 20)), [carried, carried, first],
                       "across with the size, down on its way; a body following its layout on its spring")

        XCTAssertEqual(arrange(Rect(x: 200, y: 30, width: 70, height: 20))[0].x, 170, "the size stands: on its way")

        // Moved again before the pass, it moved as far as it now stands from its last place, no further.
        places.carry(Size(width: 45, height: 0), by: 9, in: 1)
        places.carry(Size(width: 50, height: 0), by: 9, in: 1)
        XCTAssertEqual(places.carried, Size(width: 50, height: 0))
        XCTAssertEqual(arrange(Rect(x: 260, y: 30, width: 70, height: 20))[0].x, 170, "sent further than the size moved")

        places.carry(Size(width: 10, height: 0), by: 9, in: 1)
        layouts.passEnded(in: 2)
        XCTAssertEqual(places.carried, Size(width: 10, height: 0), "another window's pass")
        layouts.passEnded(in: 1)
        XCTAssertEqual(arrange(Rect(x: 265, y: 30, width: 70, height: 20))[0].x, 170, "the pass it moved in is over")
    }

    /// WHAT A PATCH PUT ELSEWHERE AMONG THE OTHERS TRAVELS, THOUGH A SIZE UNDER IT JUMPED FURTHER: two rows changing places
    /// above a panel the program grew are sent by the patch, not pushed by the panel.
    func testWhatAPatchReorderedTravelsBesideASizeSetOutright() {
        let places = TravelingPlaces()
        let layouts = TravelingLayouts(animator: Animator(), now: { 0 }, reducesMotion: { false })
        places.travelingLayouts = layouts
        places.layoutMotion = HostLayoutMotion(law: .eased(.milliseconds(200), curve: .linear), lanes: .all)
        let (first, second, panel) = (Placed(), Placed(), Placed())
        func arrange(_ children: [(Placed, UInt64, Rect)]) {
            places.patchArrived()
            places.begin(width: 400, height: 600)
            for (view, mount, place) in children {
                places.place(view, mount: mount, at: place, values: LayoutValues(), natural: { _ in .zero }, enter: nil)
            }
        }
        let (top, under) = (Rect(x: 0, y: 0, width: 400, height: 44), Rect(x: 0, y: 44, width: 400, height: 44))
        arrange([(first, 1, top), (second, 2, under), (panel, 3, Rect(x: 0, y: 88, width: 400, height: 100))])

        places.carry(Size(width: 0, height: 200), by: 3, in: 1)
        arrange([(second, 2, top), (first, 1, under), (panel, 3, Rect(x: 0, y: 88, width: 400, height: 300))])
        XCTAssertEqual(first.placedFrame, top, "sent by the patch: it sets out from where it stood")
        XCTAssertEqual(second.placedFrame, under)

        // In their places again, a size moves what stands beside it as before.
        places.carry(Size(width: 0, height: 44), by: 3, in: 1)
        arrange([(second, 2, under), (first, 1, Rect(x: 0, y: 88, width: 400, height: 44)),
                 (panel, 3, Rect(x: 0, y: 132, width: 400, height: 300))])
        XCTAssertEqual(first.placedFrame.y, 88, "carried")
    }

    /// A CHILD MADE ANEW IN ANOTHER'S PLACE PUTS NOTHING ELSEWHERE: what a size pushes after it goes with the size.
    func testAChildMadeAnewInAnothersPlaceStopsNoCarrying() {
        let places = TravelingPlaces()
        let layouts = TravelingLayouts(animator: Animator(), now: { 0 }, reducesMotion: { false })
        places.travelingLayouts = layouts
        places.layoutMotion = HostLayoutMotion(law: .eased(.milliseconds(200), curve: .linear), lanes: .all)
        let (words, anew, panel) = (Placed(), Placed(), Placed())
        func arrange(_ first: Placed, _ mount: UInt64, _ place: Rect) {
            places.patchArrived()
            places.begin(width: 400, height: 100)
            for (view, mount, place) in [(first, mount, Rect(x: 160, y: 0, width: 80, height: 20)), (panel, 2, place)] {
                places.place(view, mount: mount, at: place, values: LayoutValues(), natural: { _ in .zero }, enter: nil)
            }
        }
        arrange(words, 1, Rect(x: 150, y: 20, width: 100, height: 40))
        places.carry(Size(width: 10, height: 0), by: 2, in: 1)
        arrange(anew, 3, Rect(x: 145, y: 20, width: 110, height: 40))
        XCTAssertEqual(panel.placedFrame.x, 145, "the words made anew in their place push nothing off")
    }

    /// A property is either read into a child's place or only drawn, never both.
    func testAPropertyArrangesOrIsOnlyDrawn() {
        XCTAssertEqual(MountedElement.arrangedProperties.intersection(MountedElement.unmeasuredProperties), [])
        XCTAssertTrue(MountedElement.unmeasuredProperties.isSuperset(of: MountedElement.transformProperties))
    }

    /// HOW FAR SEVERAL SIZES MOVED IS ONE SUM, in their elements' order: what a child is held to turns on no dictionary's.
    func testCarryingDistancesAreSummedInMountOrder() {
        var sums = Set<Double>()
        for offset in UInt64(0)..<128 {
            let places = TravelingPlaces()
            let layouts = TravelingLayouts(
                animator: Animator(), now: { 0 }, reducesMotion: { false })
            places.travelingLayouts = layouts
            places.carry(Size(width: 1.1, height: 0), by: offset + 1, in: 1)
            places.carry(Size(width: 2.2, height: 0), by: offset + 2, in: 1)
            places.carry(Size(width: 3.3, height: 0), by: offset + 3, in: 1)
            sums.insert(places.carried.width)
        }
        XCTAssertEqual(sums, [6.6], "one sum however the dictionary is laid out")
    }
}

/// A view that stands where it is placed.
@MainActor
private final class Placed: PlacedView {
    var placedFrame = Rect(x: 0, y: 0, width: 0, height: 0)
}
