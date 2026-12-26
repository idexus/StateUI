// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAndroid
import StateUIConformance
import CStateUIAndroid
import XCTest

final class AndroidButtonViewTests: XCTestCase {
    static var allTests: [(String, (AndroidButtonViewTests) -> () throws -> Void)] {
        [
            ("testALinksWordsStandBesideItsPictureInATallerRow", testALinksWordsStandBesideItsPictureInATallerRow),
            ("testAPictureComeBackStandsAtTheGapSaidNow", testAPictureComeBackStandsAtTheGapSaidNow),
            ("testAButtonIsAsBigAsItsWordsAndItsRoom", testAButtonIsAsBigAsItsWordsAndItsRoom),
            ("testAButtonNoLongerARoleWearsThePlainWords", testAButtonNoLongerARoleWearsThePlainWords),
            ("testAWideButtonWhosePaddingGoesStandsAsItsTwin", testAWideButtonWhosePaddingGoesStandsAsItsTwin),
            ("testALongPressOpensASplitButtonsMenuThoughItCanBeDragged", testALongPressOpensASplitButtonsMenuThoughItCanBeDragged),
            ("testALongPressOnASplitButtonIsItsContextMenusWhereItHoldsOne", testALongPressOnASplitButtonIsItsContextMenusWhereItHoldsOne),
            ("testAScreenReaderReachesASplitsMenuByItsArrow", testAScreenReaderReachesASplitsMenuByItsArrow),
            ("testAButtonShowingItsWordsAloneDrawsNoPicture", testAButtonShowingItsWordsAloneDrawsNoPicture),
            ("testAnIconAloneFitsTheRoomInsideThePadding", testAnIconAloneFitsTheRoomInsideThePadding),
            ("testAnIconBesideWordsStandsWhereItsPositionSays", testAnIconBesideWordsStandsWhereItsPositionSays),
            ("testAWideButtonsIconStandsBesideItsWords", testAWideButtonsIconStandsBesideItsWords),
            ("testALookIsOneShapeUnderThePlatformsRipple", testALookIsOneShapeUnderThePlatformsRipple),
            ("testAToggleButtonGivenABackgroundStandsInItAloneWhileOn", testAToggleButtonGivenABackgroundStandsInItAloneWhileOn),
            ("testAToggleButtonsPictureStandsInItsWordsColor", testAToggleButtonsPictureStandsInItsWordsColor),
            ("testAToggleButtonWithNoWordsShowsNone", testAToggleButtonWithNoWordsShowsNone),
            ("testALookThePageShowsThroughCastsNoShadow", testALookThePageShowsThroughCastsNoShadow),
            ("testADisabledLookDimsAsTheThemesControlsDo", testADisabledLookDimsAsTheThemesControlsDo),
            ("testAFingerDownAndUpArePressedAndReleased", testAFingerDownAndUpArePressedAndReleased),
            ("testAFamilyChangesTheTypeface", testAFamilyChangesTheTypeface),
            ("testAnIconIsDrawnInItsWordsColor", testAnIconIsDrawnInItsWordsColor),
            ("testAnIconAloneIsDrawnInTheWordsColor", testAnIconAloneIsDrawnInTheWordsColor),
            ("testAMenusArrowStandsAfterTheWords", testAMenusArrowStandsAfterTheWords),
            ("testASplitButtonsArrowIsNotItsClick", testASplitButtonsArrowIsNotItsClick),
            ("testWhatAButtonShowsStandsInTheMiddleBesideItsArrow", testWhatAButtonShowsStandsInTheMiddleBesideItsArrow),
            ("testADestructiveButtonsWordsStandInTheThemesErrorColor", testADestructiveButtonsWordsStandInTheThemesErrorColor),
            ("testASizedIconsLiveAreaFillsItsSquare", testASizedIconsLiveAreaFillsItsSquare),
            ("testAnIconSizeWrittenAndTakenAwayShowsItsPicture", testAnIconSizeWrittenAndTakenAwayShowsItsPicture),
        ]
    }

    /// A link taller than its words - a row's other control making it so - stands them in its middle, where Android draws the
    /// picture beside them: a text view stands words at its top.
    func testALinksWordsStandBesideItsPictureInATallerRow() throws {
        try onMainActor {
            let host = AndroidRuntime.running {
                VStack { Link(address: "https://www.swift.org") { Label("Swift", icon: .link) }.height(80) }
                    .alignment(horizontal: .start)
            }
            host.layOut()
            let link = try XCTUnwrap(host.views(AndroidButtonView.self).first)
            // Gravity's vertical bits: center 16, top 48.
            XCTAssertEqual(Java.callInt(link.reference, JavaAPI.getGravity) & 0x70, 0x10)
        }
    }

    /// A gap said for one picture goes with it: the next, saying none, stands at the platform's own.
    func testAPictureComeBackStandsAtTheGapSaidNow() throws {
        try onMainActor {
            let phase = State(wrappedValue: 0)
            let host = AndroidRuntime.running(reducesMotion: true) {
                VStack {
                    Button(action: {}) {
                        let label = Label("Go", icon: phase.wrappedValue == 2 ? nil : .info)
                        return phase.wrappedValue == 1 ? label.iconSpacing(31) : label
                    }
                    Toggle(isOn: true) {
                        let label = Label("Go", icon: phase.wrappedValue == 2 ? nil : .info)
                        return phase.wrappedValue == 1 ? label.iconSpacing(31) : label
                    }
                    .kind(.button)
                }
            }
            host.layOut()
            let button = try XCTUnwrap(host.views(AndroidButtonView.self).first)
            let toggle = try XCTUnwrap(host.views(AndroidToggleButtonView.self).first)
            let gaps = { [button.reference, toggle.reference].map { Java.callInt($0, JavaAPI.getCompoundDrawablePadding) } }
            let own = gaps()
            var said: [[Int32]] = []
            for next in [1, 2, 3] {
                phase.wrappedValue = next
                host.runtime.pump.turn()
                host.layOut()
                said.append(gaps())
            }
            XCTAssertNotEqual(said[0], own, "a gap said is taken")
            XCTAssertEqual(said[2], own, "a gap gone with its picture came back with the next")
        }
    }

    /// A button is its words and its padding: the least size is the author's, never the platform theme's.
    func testAButtonIsAsBigAsItsWordsAndItsRoom() throws {
        try onMainActor {
            let host = AndroidRuntime.running(reducesMotion: true) {
                VStack {
                    Button("Go").alignment(horizontal: .center)
                    Button("Go").minimumWidth(120).alignment(horizontal: .center)
                }
            }
            host.layOut()
            let buttons = host.views(AndroidButtonView.self)
            let words = try XCTUnwrap(Self.words(of: buttons[0]))
            let room = Self.padding(of: buttons[0])

            XCTAssertEqual(buttons[0].frame.width, words.width + room.width, accuracy: 1)
            XCTAssertEqual(buttons[0].frame.height, words.height + room.height, accuracy: 1)
            XCTAssertEqual(buttons[1].frame.width, 240, "the author's least width, at two pixels a point")
        }
    }

    /// `test_wide.svg` is 80 by 40 pixels at two pixels a point: alone on a button of 40 by 40 points with 8 of
    /// padding, it fits the 48 pixels inside the padding, and stands in the middle.
    func testAnIconAloneFitsTheRoomInsideThePadding() throws {
        try onMainActor {
            let host = AndroidRuntime.running {
                Button().setValue(IconElementContract.icon, "test_wide.png").width(40).height(40).padding(8).alignment(horizontal: .start)
            }
            host.layOut()
            let button = try XCTUnwrap(host.views(AndroidButtonView.self).first)

            let size = try XCTUnwrap(Self.layerSize(of: button))
            XCTAssertTrue(size == (48, 24), "\(size)")
            XCTAssertEqual(Self.besideWords(of: button), [false, false, false, false])
        }
    }

    func testAnIconBesideWordsStandsWhereItsPositionSays() {
        onMainActor {
            let host = AndroidRuntime.running {
                VStack {
                    Button(label: { Label("Go", icon: "test_wide.png") })
                    Button(label: { Label("Go", icon: "test_wide.png").iconSide(.top) })
                }
            }
            host.layOut()
            let buttons = host.views(AndroidButtonView.self)

            XCTAssertEqual(Self.besideWords(of: buttons[0]), [true, false, false, false])
            XCTAssertEqual(Self.besideWords(of: buttons[1]), [false, true, false, false])
            XCTAssertNil(Self.layerSize(of: buttons[0]), "no icon alone in the middle")
        }
    }

    /// A button wider than its words keeps its icon beside them, the two in the middle together - not the icon at
    /// the button's edge and the words alone in the middle; the room that takes is not the button's, which still
    /// measures as its twin of its own width does.
    func testAWideButtonsIconStandsBesideItsWords() throws {
        try onMainActor {
            let host = AndroidRuntime.running {
                VStack {
                    Button(label: { Label("Log out", icon: "test_wide.png") }).width(300).alignment(horizontal: .start)
                    Button(label: { Label("Log out", icon: "test_wide.png") }).alignment(horizontal: .start)
                }
            }
            host.layOut()
            let buttons = host.views(AndroidButtonView.self)
            let gap = try XCTUnwrap(Self.gapBesideWords(of: buttons[0]))

            XCTAssertLessThan(gap, 24, "the icon \(gap) pixels from its words")
            XCTAssertEqual(
                buttons[0].measure(width: AndroidViewConstants.unspecified, height: AndroidViewConstants.unspecified).width,
                buttons[1].measure(width: AndroidViewConstants.unspecified, height: AndroidViewConstants.unspecified).width,
                "the wide button measures as its twin")
        }
    }

    /// A fill, an outline and a shape are one shape under Android's own pressed ripple - an outline alone draws
    /// one too; nothing said keeps the theme's.
    func testALookIsOneShapeUnderThePlatformsRipple() {
        onMainActor {
            let host = AndroidRuntime.running {
                VStack {
                    Button("Plain")
                    Button("Drawn").background(.firebrick).shape(.roundedRectangle(8))
                    Button("Outlined").stroke(.navy)
                }
            }
            let buttons = host.views(AndroidButtonView.self)

            XCTAssertEqual(Self.backgroundClass(of: buttons[1]), "android.graphics.drawable.RippleDrawable")
            XCTAssertEqual(Self.underTheRipple(of: buttons[1]), "stateui.android.StateUIShapeDrawable")
            XCTAssertEqual(Self.underTheRipple(of: buttons[2]), "stateui.android.StateUIShapeDrawable")
            XCTAssertNotEqual(Self.underTheRipple(of: buttons[0]), "stateui.android.StateUIShapeDrawable")
        }
    }

    /// A toggle's button given a background stands in it alone, on as off - the box a button given it stands in, no
    /// line of the theme's lit over it - its picture in the square its size says; one given none shows its state in
    /// the theme's own look.
    func testAToggleButtonGivenABackgroundStandsInItAloneWhileOn() throws {
        try onMainActor {
            let host = AndroidRuntime.running(reducesMotion: true) {
                VStack {
                    Button(label: { Label("Lock", icon: .lock).iconSize(24) }).background(.firebrick).shows(.iconOnly)
                    Toggle(isOn: true) { Label("Lock", icon: .lock).iconSize(24) }.kind(.button).background(.firebrick).shows(.iconOnly)
                    Toggle(isOn: false) { Label("Lock", icon: .lock).iconSize(24) }.kind(.button).background(.firebrick).shows(.iconOnly)
                    Toggle(isOn: true) { Label("Lock", icon: .lock) }.kind(.button).shows(.iconOnly)
                    Toggle(isOn: false) { Label("Lock", icon: .lock) }.kind(.button).shows(.iconOnly)
                }
                .alignment(horizontal: .start)
            }
            host.layOut()
            let button = try XCTUnwrap(host.views(AndroidButtonView.self).first)
            let toggles = host.views(AndroidToggleButtonView.self)
            XCTAssertEqual(toggles.count, 4)

            XCTAssertEqual(toggles[0].pixels(at: [(2, 2)]), button.pixels(at: [(2, 2)]), "the box a button given it stands in")
            XCTAssertEqual(Self.face(of: toggles[0]), Self.face(of: toggles[1]), "on as off: no line lit over it")
            XCTAssertNotEqual(Self.face(of: toggles[2]), Self.face(of: toggles[3]), "the theme's face shows its state")
        }
    }

    /// A toggle's button given no words shows none, off or on: Android's own never stand in it.
    func testAToggleButtonWithNoWordsShowsNone() throws {
        try onMainActor {
            let on = State(wrappedValue: false)
            let host = AndroidRuntime.running(reducesMotion: true) {
                VStack { Toggle(on.projectedValue).kind(.button) }
            }
            let toggle = try XCTUnwrap(host.views(AndroidToggleButtonView.self).first)
            XCTAssertEqual(toggle.text, "", "off")
            on.wrappedValue = true
            host.runtime.pump.turn()
            XCTAssertTrue(toggle.isOn)
            XCTAssertEqual(toggle.text, "", "on")
        }
    }

    /// A toggle's button draws its picture in its words' color, as a button does.
    func testAToggleButtonsPictureStandsInItsWordsColor() throws {
        try onMainActor {
            let host = AndroidRuntime.running {
                Toggle(isOn: false) { Label("Settings", icon: .settings) }.kind(.button).shows(.iconOnly)
                    .textColor(Color(hex: 0xFF0000)).background(.transparent)
                    .alignment(horizontal: .start, vertical: .top)
            }
            host.layOut()
            let toggle = try XCTUnwrap(host.views(AndroidToggleButtonView.self).first)
            let ink = UInt32(bitPattern: Java.callStaticInt(
                TestJava.testPictures, TestJava.aloneInk, .object(toggle.reference)))
            XCTAssertGreaterThan(ink >> 24, 0, "the picture is drawn")
            XCTAssertEqual(ink & 0xFF_FFFF, 0xFF_0000, String(ink, radix: 16))
        }
    }

    /// Every pixel `view` draws, row by row: the theme lights a line a few pixels thick, which points spread over
    /// the view miss on one screen and meet on another.
    @MainActor
    private static func face(of view: AndroidView) -> [UInt32] {
        let (_, _, width, height) = view.frame
        return view.pixels(at: (0..<height).flatMap { down in (0..<width).map { across in (x: across, y: down) } })
    }

    /// A look the page shows through casts no shadow: the theme lifts a button, and the shadow of a shape seen
    /// through its fill reads as a gray fill. Only an opaque fill keeps the theme's shadow.
    func testALookThePageShowsThroughCastsNoShadow() {
        onMainActor {
            let host = AndroidRuntime.running {
                VStack {
                    Button("Quiet").background(.transparent).stroke(.navy).lineWidth(1.5)
                        .shape(.roundedRectangle(10))
                    Button("Outlined").stroke(.navy)
                    Button("Drawn").background(.firebrick).shape(.roundedRectangle(8))
                }
            }
            host.layOut()

            XCTAssertEqual(host.views(AndroidButtonView.self).map(\.outlineAlpha), [0, 0, 1])
        }
    }

    /// A button drawn by its own look dims while it is disabled, as the theme's controls do.
    func testADisabledLookDimsAsTheThemesControlsDo() {
        onMainActor {
            let host = AndroidRuntime.running {
                VStack {
                    Button("On").background(.firebrick).alignment(horizontal: .start)
                    Button("Off").background(.firebrick).isEnabled(false).alignment(horizontal: .start)
                }
            }
            host.layOut()
            let buttons = host.views(AndroidButtonView.self)
            let alpha = buttons.map { ($0.pixels(at: [(2, 2)]).first ?? 0) >> 24 }

            XCTAssertEqual(alpha[0], 255)
            XCTAssertLessThan(alpha[1], 200, "the disabled one drawn at the theme's disabled opacity")
            XCTAssertGreaterThan(alpha[1], 0)
        }
    }

    /// A finger going down is the press, and lifting it the release; the click that follows is Android's own
    /// post, and heard as any other click.
    func testAFingerDownAndUpArePressedAndReleased() throws {
        try onMainActor {
            let heard = Received<String>()
            let host = AndroidRuntime.running {
                Button("Hold")
                    .onPressed { heard.values.append("pressed") }
                    .onReleased { heard.values.append("released") }
            }
            host.layOut()
            let button = try XCTUnwrap(host.views(AndroidButtonView.self).first)

            button.touch(0, x: 4, y: 4)
            XCTAssertEqual(heard.values, ["pressed"])
            button.touch(1, x: 4, y: 4)
            XCTAssertEqual(heard.values, ["pressed", "released"])
        }
    }

    func testAFamilyChangesTheTypeface() {
        onMainActor {
            let host = AndroidRuntime.running {
                VStack {
                    Button("Plain")
                    Button("Fixed").font(.family("monospace"))
                }
            }
            let buttons = host.views(AndroidButtonView.self)
            let faces = buttons.map { button in
                Java.frame { Java.callObject(button.reference, TestJava.getTypeface).map(JavaObject.init) }
            }

            XCTAssertFalse(Java.jni.IsSameObject(Java.env, faces[0]?.reference, faces[1]?.reference) != 0)
        }
    }

    /// A button whose click opens its menu shows an arrow after its words and keeps room for it, unless it shows
    /// none; a split button's arrow stands at its edge, set off by a line.
    func testAMenusArrowStandsAfterTheWords() {
        onMainActor {
            let host = AndroidRuntime.running {
                VStack {
                    Menu("Share") { Button("Mail") }
                    Menu("Share") { Button("Mail") }.showsMenuArrow(false)
                    Button("Save") {}.menu { Button("Save as") }
                    Button("Save") {}.contextMenu { Button("Save as") }
                }
            }
            host.layOut()
            let buttons = host.views(AndroidButtonView.self)

            XCTAssertEqual(buttons.map(Self.layers(of:)), [[2], [], [3, 4], []], "a mark, none, an arrow and its line")
            XCTAssertGreaterThan(Self.padding(of: buttons[0]).width, Self.padding(of: buttons[1]).width, "room for it")
            XCTAssertGreaterThan(Self.padding(of: buttons[2]).width, Self.padding(of: buttons[0]).width)
        }
    }

    /// A long press on a split button opens its menu - the road TalkBack offers - whether or not the button can be
    /// dragged: one owner decides what a long press does.
    func testALongPressOpensASplitButtonsMenuThoughItCanBeDragged() throws {
        try onMainActor {
            let drags = State(wrappedValue: true)
            let heard = Received<String>()
            let host = AndroidRuntime.running {
                Button("Save") {}.menu { Button("Save as") }
                    .dragText("Save").isDraggable(drags.wrappedValue).onDragStarting { heard.values.append("drag") }
            }
            host.layOut()
            let save = try XCTUnwrap(host.views(AndroidButtonView.self).first)

            XCTAssertTrue(Java.callBool(save.reference, Self.performLongClick), "long-pressed, it opens its menu")
            drags.wrappedValue = false
            host.runtime.pump.turn()
            XCTAssertTrue(Java.callBool(save.reference, Self.performLongClick), "and so where it cannot be dragged")
            XCTAssertEqual(heard.values, [], "no drag")
        }
    }

    /// A long press on a split button holding a context menu is the context menu's: the button lets it go on to
    /// Android's own; with its context menu emptied, the long press opens the split's menu again.
    func testALongPressOnASplitButtonIsItsContextMenusWhereItHoldsOne() throws {
        try onMainActor {
            let offered = State(wrappedValue: true)
            let host = AndroidRuntime.running {
                Button("Save") {}.menu { Button("Save as") }
                    .contextMenu { if offered.wrappedValue { Button("Copy") } }
            }
            host.layOut()
            let save = try XCTUnwrap(host.views(AndroidButtonView.self).first)

            XCTAssertFalse(save.longClicked(), "the long press goes on to the context menu")
            offered.wrappedValue = false
            host.runtime.pump.turn()
            XCTAssertTrue(save.longClicked(), "no context menu, the split's menu")
        }
    }

    /// A SCREEN READER REACHES A SPLIT'S MENU BY ITS ARROW: TalkBack takes no part of a press, so a split button offers
    /// its arrow as an action of its own, named by the platform's word for more, opening the split's menu - beside a
    /// context menu, which a long press opens, too; the application hears nothing of it, and an action of its own of
    /// the same word is heard as before. A button with no split offers none, and a disabled split opens nothing.
    /// Design: docs/design/platforms/android/controls.md#a-buttons-menu
    func testAScreenReaderReachesASplitsMenuByItsArrow() {
        onMainActor {
            let heard = Received<String>()
            let host = AndroidRuntime.running {
                VStack {
                    Button("Save") {}.menu { Button("Save as") }.contextMenu { Button("Copy") }
                    Button("Share") {}.menu { Button("Mail") }
                        .accessibilityAction(CoreLink().chromeWords.more) { heard.values.append("the author's") }
                    Button("Plain") {}
                    Button("Off") {}.menu { Button("Off as") }.isEnabled(false)
                }
            }
            host.layOut()
            var shown: [String] = []
            let showing = AndroidButtonView.showsMenu
            AndroidButtonView.showsMenu = { shown.append($0.text) }
            defer { AndroidButtonView.showsMenu = showing }
            let buttons = host.views(AndroidButtonView.self)
            let more = CoreLink().chromeWords.more

            XCTAssertEqual(TestAccessibility.actionWords(of: buttons[0]).filter { $0 == more }.count, 1, "its arrow")
            XCTAssertTrue(TestAccessibility.perform(more, on: buttons[0]))
            XCTAssertEqual(shown, ["Save"], "the split's menu, beside its context menu")

            XCTAssertEqual(TestAccessibility.actionWords(of: buttons[1]).filter { $0 == more }.count, 2, "the author's and its arrow")
            XCTAssertTrue(TestAccessibility.perform(more, at: 0, on: buttons[1]))
            host.runtime.pump.turn()
            XCTAssertEqual(heard.values, ["the author's"], "the author's action heard")
            XCTAssertEqual(shown, ["Save"])
            XCTAssertTrue(TestAccessibility.perform(more, at: 1, on: buttons[1]))
            host.runtime.pump.turn()
            XCTAssertEqual(shown, ["Save", "Share"], "its arrow opens the split's menu")
            XCTAssertEqual(heard.values, ["the author's"], "of which the application hears nothing")

            XCTAssertFalse(TestAccessibility.actionWords(of: buttons[2]).contains(more), "no split, no arrow")
            XCTAssertFalse(TestAccessibility.perform(more, on: buttons[3]), "a disabled split takes no ask")
            XCTAssertEqual(shown, ["Save", "Share"], "and opens nothing")
        }
    }

    /// A button showing its words alone draws no picture: Android's button holds none beside its words, where one
    /// showing both holds its picture there.
    func testAButtonShowingItsWordsAloneDrawsNoPicture() {
        onMainActor {
            let host = AndroidRuntime.running {
                VStack {
                    Button {} label: { Label("Add", icon: .add) }.shows(.textAndIcon)
                    Button {} label: { Label("Add", icon: .add) }.shows(.textOnly)
                }
            }
            host.layOut()
            let buttons = host.views(AndroidButtonView.self)

            XCTAssertTrue(Self.besideWords(of: buttons[0]).contains(true), "its picture beside its words")
            XCTAssertEqual(Self.besideWords(of: buttons[1]), [false, false, false, false], "its words alone")
            XCTAssertEqual(buttons[1].text, "Add")
        }
    }

    @MainActor private static let performLongClick = Java.method(JavaAPI.view, "performLongClick", "()Z")

    /// A finger on a split button's arrow opens its menu rather than clicking it; anywhere else it clicks it.
    func testASplitButtonsArrowIsNotItsClick() throws {
        try onMainActor {
            let heard = Received<String>()
            let host = AndroidRuntime.running {
                Button("Save") { heard.values.append("save") }.menu { Button("Save as") }
            }
            host.layOut()
            let save = try XCTUnwrap(host.views(AndroidButtonView.self).first)
            let (_, _, width, height) = save.frame

            // Down where the finger clicks, lifted off the button, so the click is the test's alone.
            @MainActor func click(at x: Float) {
                save.touch(0, x: x, y: Float(height) / 2)
                save.touch(1, x: -100, y: -100)
                save.click()
            }
            click(at: Float(width) - 8)
            XCTAssertEqual(heard.values, [], "the arrow")
            click(at: 8)
            XCTAssertEqual(heard.values, ["save"], "the button")
        }
    }

    /// What a button holding a menu shows stands in the middle beside its arrow: words with the arrow after them one
    /// group, as far from either edge; a picture alone in the middle of the room before the arrow.
    func testWhatAButtonShowsStandsInTheMiddleBesideItsArrow() throws {
        try onMainActor {
            let host = AndroidRuntime.running(reducesMotion: true) {
                HStack {
                    Menu("Share") { Button("Mail") }.padding(horizontal: 16, vertical: 8)
                    Menu { Button("Mail") } label: { Label("More", icon: .more) }.shows(.iconOnly).padding(horizontal: 16, vertical: 8)
                }
                .alignment(horizontal: .start)
            }
            host.layOut()
            let buttons = host.views(AndroidButtonView.self)
            let (share, more) = (buttons[0], buttons[1])

            // Material's arrow fills the middle half of its square across.
            let width = Float(share.frame.width)
            let wordsLeft = try XCTUnwrap(Self.wordsLeft(of: share))
            let (markWidth, markRight) = try XCTUnwrap(Self.layer(0, of: share))
            let arrowRight = width - Float(markRight) - Float(markWidth) / 4
            XCTAssertEqual(wordsLeft, width - arrowRight, accuracy: 2, "words at \(wordsLeft), arrow to \(arrowRight)")

            let (_, pictureRight) = try XCTUnwrap(Self.layer(0, of: more))
            let left = Java.callInt(more.reference, JavaAPI.getPaddingLeft)
            let right = Java.callInt(more.reference, JavaAPI.getPaddingRight)
            let room = (Float(left) + Float(more.frame.width) - Float(right)) / 2
            XCTAssertEqual((Float(more.frame.width) - Float(pictureRight)) / 2, room, accuracy: 1, "the picture's middle")
        }
    }

    /// Where the button's line of words begins, in pixels of its own.
    @MainActor
    private static func wordsLeft(of button: AndroidButtonView) -> Float? {
        guard let layout = Java.callObject(button.reference, TestJava.getLayout) else { return nil }
        defer { Java.release(local: layout) }
        return Float(Java.callInt(button.reference, JavaAPI.getCompoundPaddingLeft))
            + Java.callFloat(layout, TestJava.getLineLeft, .int(0))
    }

    /// The width of the foreground's layer `index` and how far its room stands in from the right, in pixels.
    @MainActor
    private static func layer(_ index: Int32, of button: AndroidButtonView) -> (Int32, Int32)? {
        Java.frame {
            guard let layer = Java.callObject(button.reference, TestJava.getForeground) else { return nil }
            return (Java.callInt(layer, TestJava.getLayerWidth, .int(index)),
                    Java.callInt(layer, TestJava.getLayerInsetRight, .int(index)))
        }
    }

    /// The ids of the layers the button's foreground draws, in order.
    @MainActor
    private static func layers(of button: AndroidButtonView) -> [Int32] {
        Java.frame {
            guard let layer = Java.callObject(button.reference, TestJava.getForeground),
                  Java.jni.IsInstanceOf(Java.env, layer, TestJava.layerDrawable) != 0
            else { return [] }
            return (0..<Java.callInt(layer, TestJava.getNumberOfLayers)).map { Java.callInt(layer, TestJava.getId, .int($0)) }
        }
    }

    /// The size of the icon standing alone in the middle, in pixels; nil where none does.
    @MainActor
    private static func layerSize(of button: AndroidButtonView) -> (Int32, Int32)? {
        Java.frame {
            guard let layer = Java.callObject(button.reference, TestJava.getForeground) else { return nil }
            return (Java.callInt(layer, TestJava.getLayerWidth, .int(0)), Java.callInt(layer, TestJava.getLayerHeight, .int(0)))
        }
    }

    /// Whether a picture stands before the words, above them, after them and below them.
    @MainActor
    private static func besideWords(of button: AndroidButtonView) -> [Bool] {
        Java.frame {
            guard let drawables = Java.callObject(button.reference, TestJava.getCompoundDrawablesRelative) else { return [] }
            return (0..<4).map { index in
                let drawable = Java.jni.GetObjectArrayElement(Java.env, drawables, jsize(index))
                defer { Java.release(local: drawable) }
                return drawable != nil
            }
        }
    }

    /// The Java class of what the button's background draws first: under a ripple, its content.
    @MainActor
    private static func underTheRipple(of button: AndroidButtonView) -> String {
        Java.frame {
            guard let background = Java.callObject(button.reference, JavaAPI.getBackground),
                  let content = Java.callObject(background, TestJava.getLayer, .int(0)),
                  let type = Java.callObject(content, TestJava.getClass)
            else { return "" }
            return Java.text(Java.callObject(type, TestJava.getName))
        }
    }

    /// The Java class of the button's background.
    @MainActor
    private static func backgroundClass(of button: AndroidButtonView) -> String {
        Java.frame {
            guard let background = Java.callObject(button.reference, JavaAPI.getBackground),
                  let type = Java.callObject(background, TestJava.getClass)
            else { return "" }
            return Java.text(Java.callObject(type, TestJava.getName))
        }
    }

    /// The pixels the button's one line of words takes.
    @MainActor
    private static func words(of button: AndroidButtonView) -> (width: Int32, height: Int32)? {
        guard let layout = Java.callObject(button.reference, TestJava.getLayout) else { return nil }
        defer { Java.release(local: layout) }
        let width = Java.callFloat(layout, TestJava.getLineWidth, .int(0))
        return (Int32(width.rounded(.up)), Java.callInt(layout, TestJava.getLayoutHeight))
    }

    /// The pixels between the picture before the words and the words: the drawable's padding, and where the line
    /// of words starts in the room beside the picture.
    @MainActor
    private static func gapBesideWords(of button: AndroidButtonView) -> Float? {
        guard let layout = Java.callObject(button.reference, TestJava.getLayout) else { return nil }
        defer { Java.release(local: layout) }
        return Java.callFloat(layout, TestJava.getLineLeft, .int(0))
            + Float(Java.callInt(button.reference, TestJava.getCompoundDrawablePadding))
    }

    /// The pixels of padding around the button's words, across and down.
    @MainActor
    private static func padding(of button: AndroidButtonView) -> (width: Int32, height: Int32) {
        let reference = button.reference
        return (
            Java.callInt(reference, JavaAPI.getPaddingLeft) + Java.callInt(reference, JavaAPI.getPaddingRight),
            Java.callInt(reference, JavaAPI.getPaddingTop) + Java.callInt(reference, JavaAPI.getPaddingBottom)
        )
    }

    /// An icon beside a button's words is drawn in their color.
    func testAnIconIsDrawnInItsWordsColor() throws {
        try onMainActor {
            let host = AndroidRuntime.running {
                Button(label: { Label("Add", icon: .add) }).textColor(Color(hex: 0xFF0000))
            }
            host.layOut()

            let button = try XCTUnwrap(host.views(AndroidButtonView.self).first)
            let ink = UInt32(bitPattern: Java.callStaticInt(
                TestJava.testPictures, TestJava.iconInk, .object(button.reference)))
            XCTAssertGreaterThan(ink >> 24, 0, "the icon is drawn")
            XCTAssertEqual(ink & 0xFF_FFFF, 0xFF_0000, String(ink, radix: 16))
            XCTAssertEqual(ink >> 24, 0xFF, "as opaque as its words: \(String(ink, radix: 16))")
        }
    }

    /// An icon standing alone in a button with no words gives the button its size - the icon's own inside the
    /// padding - and is drawn in the color its words would take.
    func testAnIconAloneIsDrawnInTheWordsColor() throws {
        try onMainActor {
            let host = AndroidRuntime.running {
                Button().setValue(IconElementContract.icon, .settings).textColor(Color(hex: 0xFF0000))
                    .alignment(horizontal: .start, vertical: .top)
            }
            host.layOut()

            let button = try XCTUnwrap(host.views(AndroidButtonView.self).first)
            XCTAssertGreaterThanOrEqual(button.frame.width, 24, "\(button.frame)")
            XCTAssertGreaterThanOrEqual(button.frame.height, 24, "\(button.frame)")
            let ink = UInt32(bitPattern: Java.callStaticInt(
                TestJava.testPictures, TestJava.aloneInk, .object(button.reference)))
            let padding = [JavaAPI.getPaddingLeft, JavaAPI.getPaddingTop, JavaAPI.getPaddingRight, JavaAPI.getPaddingBottom]
                .map { Java.callInt(button.reference, $0) }
            XCTAssertGreaterThan(ink >> 24, 0, "the icon is drawn: \(button.frame) padding \(padding)")
            XCTAssertEqual(ink & 0xFF_FFFF, 0xFF_0000, String(ink, radix: 16))
            XCTAssertEqual(ink >> 24, 0xFF, "as opaque as its words: \(String(ink, radix: 16))")
        }
    }

    /// A destructive action's words stand in the theme's color for an error where the tree colors them not; a
    /// color the tree states wins.
    func testADestructiveButtonsWordsStandInTheThemesErrorColor() throws {
        try onMainActor {
            let host = AndroidRuntime.running {
                VStack {
                    Button("Delete").role(.destructive)
                    Button("Erase").role(.destructive).textColor(Color(hex: 0x0000FF))
                    Button("Plain")
                }
            }
            host.layOut()

            let buttons = host.views(AndroidButtonView.self)
            XCTAssertEqual(buttons.count, 3)
            let error = try XCTUnwrap(Java.frame {
                Java.callStaticObject(JavaAPI.views, JavaAPI.errorWords, .object(AndroidRuntime.context))
                    .map { Java.callInt($0, TestJava.getDefaultColor) }
            })
            let words = buttons.map { button in
                Java.frame {
                    Java.callObject(button.reference, JavaAPI.getTextColors).map { Java.callInt($0, TestJava.getDefaultColor) }
                }
            }
            XCTAssertEqual(words[0], error, "the theme's error color")
            XCTAssertEqual(words[1].map { UInt32(bitPattern: $0) & 0xFF_FFFF }, 0x00_00FF, "the tree's color wins")
            XCTAssertNotEqual(words[2], error)
        }
    }

    /// A button whose role goes - the window's main action, a destructive one - wears the plain words again, as one
    /// that never had a role does.
    func testAButtonNoLongerARoleWearsThePlainWords() throws {
        for role in [ButtonRole.primary, .destructive] {
            try onMainActor {
                let given = State(wrappedValue: true)
                let host = AndroidRuntime.running {
                    VStack {
                        if given.wrappedValue { Button("Save").role(role).id("save") } else { Button("Save").id("save") }
                        Button("Plain").id("plain")
                    }
                }
                host.layOut()
                @MainActor func words(_ id: String) throws -> Int32? {
                    let button = try XCTUnwrap(host.view(id: .named(id)) as? AndroidButtonView)
                    return Java.frame {
                        Java.callObject(button.reference, JavaAPI.getTextColors).map { Java.callInt($0, TestJava.getDefaultColor) }
                    }
                }
                XCTAssertNotEqual(try words("save"), try words("plain"), "\(role)'s own words")

                given.wrappedValue = false
                host.runtime.pump.turn()
                XCTAssertEqual(try words("save"), try words("plain"), "\(role) gone")
            }
        }
    }

    /// A wide button whose padding the tree gives and takes back stands as its twin that never had one, once its box
    /// lands: the padding it goes back to is the platform's, not the room it added beside its icon.
    func testAWideButtonWhosePaddingGoesStandsAsItsTwin() throws {
        try onMainActor {
            let clock = DriverClock()
            let padded = State(wrappedValue: false)
            let host = AndroidRuntime.running(clock: clock) {
                VStack {
                    if padded.wrappedValue {
                        Button(label: { Label("Log out", icon: "test_wide.png") }).width(300).alignment(horizontal: .start).padding(4)
                            .id("changing")
                    } else {
                        Button(label: { Label("Log out", icon: "test_wide.png") }).width(300).alignment(horizontal: .start).id("changing")
                    }
                    Button(label: { Label("Log out", icon: "test_wide.png") }).width(300).alignment(horizontal: .start).id("twin")
                }
            }
            host.layOut()
            for given in [true, false] {
                padded.wrappedValue = given
                host.runtime.pump.turn()
                host.layOut()
            }
            clock.now = 10_000
            host.frame()
            @MainActor func padding(_ id: String) throws -> [Int32] {
                let button = try XCTUnwrap(host.view(id: .named(id)))
                return [JavaAPI.getPaddingLeft, JavaAPI.getPaddingTop, JavaAPI.getPaddingRight, JavaAPI.getPaddingBottom]
                    .map { Java.callInt(button.reference, $0) }
            }
            XCTAssertEqual(try padding("changing"), try padding("twin"))
        }
    }

    /// A platform icon in the square `.iconSize` writes stands by its live area - the 20 of Material's 24 its glyphs
    /// keep to fills the square, its margin past it: the info circle, which spans the live area, fills it; a plus
    /// keeps its 14 of the 20. The button is the square and its padding. Unsized, the same icon is its whole canvas.
    func testASizedIconsLiveAreaFillsItsSquare() throws {
        try onMainActor {
            let host = AndroidRuntime.running {
                VStack {
                    Button(label: { Label("Info", icon: .info).iconSize(15) }).shows(.iconOnly).textColor(Color(hex: 0xFF0000))
                    Button(label: { Label("Add", icon: .add).iconSize(15) }).shows(.iconOnly).textColor(Color(hex: 0xFF0000))
                    Button(label: { Label("Info", icon: .info) }).shows(.iconOnly).textColor(Color(hex: 0xFF0000))
                }
                .alignment(horizontal: .start, vertical: .top)
            }
            host.layOut()
            let buttons = host.views(AndroidButtonView.self)
            XCTAssertEqual(buttons.count, 3)
            let shares = try buttons.map { try XCTUnwrap(Self.inkShare(of: $0)) }
            let square = try XCTUnwrap(Self.layerSize(of: buttons[0]))
            let across = Java.callInt(buttons[0].reference, JavaAPI.getPaddingLeft)
                + Java.callInt(buttons[0].reference, JavaAPI.getPaddingRight)
            XCTAssertEqual(buttons[0].measure(width: 0, height: 0).width, square.0 + across,
                           "the button is its square and its padding")
            XCTAssertGreaterThan(shares[0], 0.95, "the info circle spans the live area: \(shares)")
            XCTAssertEqual(shares[1], 14.0 / 20.0, accuracy: 0.06, "a plus keeps its share of the live area: \(shares)")
            XCTAssertEqual(shares[2], 20.0 / 24.0, accuracy: 0.05, "unsized, its whole canvas: \(shares)")
        }
    }

    /// A size written on a button that stays, then taken away, shows the picture each says: the live area in the
    /// square, then the whole canvas again.
    func testAnIconSizeWrittenAndTakenAwayShowsItsPicture() throws {
        try onMainActor {
            let sized = State(wrappedValue: false)
            let host = AndroidRuntime.running {
                VStack {
                    if sized.wrappedValue {
                        Button(label: { Label("Info", icon: .info).iconSize(15) }).shows(.iconOnly).textColor(Color(hex: 0xFF0000)).id("changing")
                    } else {
                        Button(label: { Label("Info", icon: .info) }).shows(.iconOnly).textColor(Color(hex: 0xFF0000))
                            .id("changing")
                    }
                }
                .alignment(horizontal: .start, vertical: .top)
            }
            var shares: [Double] = []
            for given in [false, true, false] {
                sized.wrappedValue = given
                host.runtime.pump.turn()
                host.layOut()
                let button = try XCTUnwrap(host.views(AndroidButtonView.self).first)
                shares.append(try XCTUnwrap(Self.inkShare(of: button)))
            }
            XCTAssertEqual(shares[0], 20.0 / 24.0, accuracy: 0.05, "\(shares)")
            XCTAssertGreaterThan(shares[1], 0.95, "\(shares)")
            XCTAssertEqual(shares[2], 20.0 / 24.0, accuracy: 0.05, "\(shares)")
        }
    }

    /// How much of its picture's side, the larger way, the button's red ink spans - its icon drawn in its words'
    /// red over the layer the picture is laid out in.
    @MainActor
    private static func inkShare(of button: AndroidButtonView) -> Double? {
        guard let layer = layerSize(of: button), max(layer.0, layer.1) > 0 else { return nil }
        let (_, _, width, height) = button.frame
        var points: [(x: Int32, y: Int32)] = []
        for y in 0..<height { for x in 0..<width { points.append((x, y)) } }
        var (left, top, right, bottom) = (Int32.max, Int32.max, Int32.min, Int32.min)
        for (point, pixel) in zip(points, button.pixels(at: points))
        where pixel >> 24 > 0x80 && (pixel >> 16) & 0xFF > 0xC0 && (pixel >> 8) & 0xFF < 0x60 {
            (left, top) = (min(left, point.x), min(top, point.y))
            (right, bottom) = (max(right, point.x), max(bottom, point.y))
        }
        guard right >= left else { return nil }
        return Double(max(right - left + 1, bottom - top + 1)) / Double(max(layer.0, layer.1))
    }
}
