// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAndroid
import StateUIConformance
import XCTest

/// Words in a stack as wide as they are, which travels on a 400 ms linear law as they change.
private struct SaidPage: View {
    let open: State<Bool>

    var body: some View {
        VStack {
            VStack {
                Text(open.wrappedValue ? "The popover shows" : "The popover is closed").font(.size(13)).id("said")
            }
            .alignment(horizontal: .start)
            .id("stack")
        }
        .motionLaw(.eased(.milliseconds(400), curve: .linear))
        .alignment(vertical: .top)
    }
}

/// A stack's children travel to the places a patch gives them; one that joins fades in, one hidden fades out first.
final class AndroidLayoutMotionTests: XCTestCase {
    static var allTests: [(String, (AndroidLayoutMotionTests) -> () throws -> Void)] {
        [
            ("testATextsWordsStandAtTheWidthItTravelsTo", testATextsWordsStandAtTheWidthItTravelsTo),
            ("testAButtonsGrownWordsShowAtOnceInItsGrowingBox", testAButtonsGrownWordsShowAtOnceInItsGrowingBox),
            ("testAButtonThatTraveledStandsAsItsTwinOnceItLands", testAButtonThatTraveledStandsAsItsTwinOnceItLands),
            ("testAPictureAloneThatShrinksIsMeasuredAsItLands", testAPictureAloneThatShrinksIsMeasuredAsItLands),
            ("testALabelInAStackThatTravelsKeepsItsWordsOnOneLine", testALabelInAStackThatTravelsKeepsItsWordsOnOneLine),
            ("testAChildAPatchMovesTravelsToItsNewPlace", testAChildAPatchMovesTravelsToItsNewPlace),
            ("testAChildThatJoinsAStandingStackFadesIn", testAChildThatJoinsAStandingStackFadesIn),
            ("testWithLessMotionEveryChildArrives", testWithLessMotionEveryChildArrives),
            ("testAStackClosesOverARowOnceItsFadeLands", testAStackClosesOverARowOnceItsFadeLands),
            ("testARowShownAgainMidFadeComesBackFromWhereItStands", testARowShownAgainMidFadeComesBackFromWhereItStands),
            ("testARowLeavingByItsExitIsDrawnUntilItLands", testARowLeavingByItsExitIsDrawnUntilItLands),
        ]
    }

    /// A vertical stack of 100 x 40 labels in `order`, traveling on a 200 ms linear law; `hidden` fade out in 100 ms.
    private static func stack(_ order: [String], hidden: Set<String> = []) -> HostPatch {
        var stack = HostPatch(id: .named("stack"), type: .stack)
        stack.layoutMotion = HostLayoutMotion(law: .eased(.milliseconds(200), curve: .linear), lanes: .all)
        stack.children = .arranged(order.map { name in
            var row = HostPatch(id: .named(name), type: .text)
            row.properties = [
                .text: .string(name), VisualElementContract.width.token: .number(100),
                VisualElementContract.height.token: .number(40),
            ]
            row.properties[.isVisible] = .bool(!hidden.contains(name))
            row.layoutMotion = HostLayoutMotion(law: .eased(.milliseconds(100), curve: .linear), lanes: .all)
            return row
        })
        return stack
    }

    /// A row leaving a standing stack by its exit stays drawn where it stood - held by its stack still, deaf to
    /// touches, fading as its effect says - while the row below it closes over its place; as the exit lands the
    /// stack holds it no more.
    func testARowLeavingByItsExitIsDrawnUntilItLands() throws {
        try onMainActor {
            let clock = DriverClock()
            let host = AndroidRuntime.bare(clock: clock)
            let leaving = Transition(enter: .identity, exit: .opacity.combined(with: .translation(x: 40)))
            func rows(_ order: [String]) -> HostPatch {
                var stack = HostPatch(id: .named("stack"), type: .stack)
                stack.layoutMotion = HostLayoutMotion(law: .eased(.milliseconds(200), curve: .linear), lanes: .all)
                stack.children = .arranged(order.map { name in
                    var row = HostPatch(id: .named(name), type: .text)
                    row.properties = [
                        .text: .string(name), VisualElementContract.width.token: .number(100),
                        VisualElementContract.height.token: .number(40),
                    ]
                    if name == "b" { row.properties[.transition] = leaving.memberValue }
                    row.layoutMotion = HostLayoutMotion(law: .eased(.milliseconds(200), curve: .linear), lanes: .all)
                    return row
                })
                return stack
            }
            host.apply(rows(["a", "b", "c"]))
            let layout = try XCTUnwrap(host.view(id: .named("stack")) as? AndroidLayoutView)
            layout.layOut(width: 600, height: 400)
            let gone = try XCTUnwrap(host.view(id: .named("b")))
            let below = try XCTUnwrap(host.view(id: .named("c")))
            let (stood, start) = (gone.frame, below.frame.y)

            host.apply(rows(["a", "c"]))
            layout.layOut(width: 600, height: 400)
            XCTAssertTrue(layout.leaving.contains { $0 === gone }, "still held by its stack")
            XCTAssertTrue(gone.frame == stood, "where it stood")

            clock.now = 100
            host.frame()
            layout.layOut(width: 600, height: 400)
            XCTAssertEqual(gone.opacity, 0.5, accuracy: 1e-6, "half way out")
            XCTAssertTrue(gone.frame == stood, "no layout places it any more")
            XCTAssertEqual(
                Double(start - below.frame.y), Double(start - stood.y) / 2, accuracy: 2, "the row below closes meanwhile")

            clock.now = 200
            host.frame()
            layout.layOut(width: 600, height: 400)
            XCTAssertTrue(layout.leaving.isEmpty, "held no more as its exit lands")
            XCTAssertEqual(below.frame.y, stood.y, "and the row below stands in its place")
        }
    }

    /// A label whose width travels has its words laid out once, at the width it is bound for, standing in its box as
    /// the box stands - the box travels its own width and cuts them - measured as it stands with no frame, and stands
    /// them itself once it lands.
    /// Its ground is drawn, so its box cuts its words on the way; a text drawing none stands them whole.
    func testATextsWordsStandAtTheWidthItTravelsTo() throws {
        try onMainActor {
            let clock = DriverClock()
            let long = State(wrappedValue: false)
            let host = AndroidRuntime.running(clock: clock) {
                VStack { Text(long.wrappedValue ? "Text & typing" : "Text").background(.red).alignment(horizontal: .start).id("caption") }
                    .motionLaw(.eased(.milliseconds(200), curve: .linear))
                    .width(300)
                    .alignment(horizontal: .start, vertical: .top)
            }
            host.layOut()
            let label = try XCTUnwrap(host.view(id: .named("caption")))
            let start = label.frame.width
            let unspecified = AndroidViewConstants.unspecified

            long.wrappedValue = true
            host.runtime.pump.turn()
            host.layOut()
            clock.now = 100
            host.frame()
            let (midway, wordsMidway, cutMidway) = (label.frame.width, Self.wordsWidth(of: label), Self.cuts(label))
            let measuredMidway = label.measure(width: unspecified, height: unspecified)
            clock.now = 200
            host.frame()

            XCTAssertGreaterThan(label.frame.width, start + 2, "the caption grew")
            XCTAssertEqual(Double(midway), Double(start + label.frame.width) / 2, accuracy: 2, "its box halfway")
            XCTAssertEqual(wordsMidway, Self.wordsWidth(of: label), "its words laid out at the width it is bound for")
            XCTAssertTrue(cutMidway, "the box cuts its words on the way")
            XCTAssertFalse(Self.cuts(label), "and cuts nothing standing")
            let measured = label.measure(width: unspecified, height: unspecified)
            XCTAssertTrue(measuredMidway == measured, "measured on the way as it stands: \(measuredMidway) for \(measured)")
        }
    }

    /// A button whose new words need more than its box shows them at once, laid out for the box it is bound for and
    /// standing in its middle while the box grows - cut by it - and as it lands.
    func testAButtonsGrownWordsShowAtOnceInItsGrowingBox() throws {
        try onMainActor {
            let clock = DriverClock()
            let enabled = State(wrappedValue: true)
            let host = AndroidRuntime.running(clock: clock) {
                VStack { Button(enabled.wrappedValue ? "On" : "Switched off") {}.alignment(horizontal: .center).id("toggle") }
                    .motionLaw(.eased(.milliseconds(200), curve: .linear))
                    .width(300)
                    .alignment(vertical: .top)
            }
            host.layOut()
            let button = try XCTUnwrap(host.view(id: .named("toggle")) as? AndroidButtonView)
            let start = button.frame.width

            enabled.wrappedValue = false
            host.runtime.pump.turn()
            host.layOut()
            clock.now = 100
            host.frame()
            let (midway, saidMidway, wordsMidway) = (button.frame.width, button.text, Self.wordsWidth(of: button))
            let (left, right) = (
                Java.callInt(button.reference, JavaAPI.getPaddingLeft), Java.callInt(button.reference, JavaAPI.getPaddingRight))
            clock.now = 200
            host.frame()

            XCTAssertEqual(saidMidway, "Switched off", "midway, its new words")
            XCTAssertEqual(Double(midway), Double(start + button.frame.width) / 2, accuracy: 2, "in a box halfway grown")
            XCTAssertEqual(wordsMidway, Self.wordsWidth(of: button), "laid out as they land")
            XCTAssertLessThan(left, 0, "reaching past the box's start")
            XCTAssertEqual(left, right, accuracy: 1, "standing in its middle")
            XCTAssertFalse(Self.cuts(button), "and cutting nothing as it lands")
            XCTAssertEqual(button.text, "Switched off")
            XCTAssertGreaterThan(button.frame.width, start + 10)
        }
    }

    /// A button whose box traveled stands, once it lands, as its twin that never traveled: its padding is its
    /// background's and its icon's room again, with nothing of its words' frame left in it.
    func testAButtonThatTraveledStandsAsItsTwinOnceItLands() throws {
        try onMainActor {
            let clock = DriverClock()
            let long = State(wrappedValue: false)
            let host = AndroidRuntime.running(clock: clock) {
                VStack {
                    Button(label: { Label(long.wrappedValue ? "Log out now" : "Log out", icon: "test_wide.png") }).alignment(horizontal: .start)
                        .id("traveled")
                    Button(label: { Label("Log out now", icon: "test_wide.png") }).alignment(horizontal: .start).id("twin")
                }
                .motionLaw(.eased(.milliseconds(200), curve: .linear))
                .width(300)
                .alignment(vertical: .top)
            }
            host.layOut()
            long.wrappedValue = true
            host.runtime.pump.turn()
            host.layOut()
            clock.now = 100
            host.frame()
            let traveled = try XCTUnwrap(host.view(id: .named("traveled")))
            let (midway, midwayWidth) = (Self.padding(of: traveled), traveled.frame.width)
            clock.now = 200
            host.frame()
            host.layOut()

            let twin = try XCTUnwrap(host.view(id: .named("twin")))
            XCTAssertLessThan(midwayWidth, twin.frame.width, "its box on the way")
            XCTAssertNotEqual(midway, Self.padding(of: twin), "its words' frame in its padding on the way")
            XCTAssertEqual(Self.padding(of: traveled), Self.padding(of: twin), "and nothing of it once it lands")
            XCTAssertTrue(traveled.frame.width == twin.frame.width, "in a box as wide")
        }
    }

    /// A button showing its picture alone whose box shrinks is measured on the way as it lands: what its words'
    /// frame reaches into its padding is taken back from the picture's room too.
    func testAPictureAloneThatShrinksIsMeasuredAsItLands() throws {
        try onMainActor {
            let clock = DriverClock()
            let large = State(wrappedValue: true)
            let host = AndroidRuntime.running(clock: clock) {
                VStack {
                    Button(label: { Label("Info", icon: .info).iconSize(large.wrappedValue ? 40 : 15) }).shows(.iconOnly)
                        .alignment(horizontal: .start).id("info")
                }
                .motionLaw(.eased(.milliseconds(200), curve: .linear))
                .width(300)
                .alignment(vertical: .top)
            }
            host.layOut()
            let button = try XCTUnwrap(host.view(id: .named("info")))
            let unspecified = AndroidViewConstants.unspecified

            large.wrappedValue = false
            host.runtime.pump.turn()
            host.layOut()
            clock.now = 100
            host.frame()
            let (wide, measured) = (button.frame.width, button.measure(width: unspecified, height: unspecified))
            clock.now = 200
            host.frame()

            XCTAssertGreaterThan(wide, button.frame.width + 2, "its box on the way")
            let landed = button.measure(width: unspecified, height: unspecified)
            XCTAssertTrue(measured == landed, "measured on the way as it lands: \(measured) for \(landed)")
        }
    }

    /// The padding a view stands with, in pixels: left, top, right, bottom.
    @MainActor
    private static func padding(of view: AndroidView) -> [Int32] {
        [JavaAPI.getPaddingLeft, JavaAPI.getPaddingTop, JavaAPI.getPaddingRight, JavaAPI.getPaddingBottom]
            .map { Java.callInt(view.reference, $0) }
    }

    /// The width a text view's words are laid out for, in pixels.
    @MainActor
    private static func wordsWidth(of view: AndroidView) -> Int32 {
        Java.frame {
            guard let words = Java.callObject(view.reference, JavaAPI.getTextLayout) else { return -1 }
            return Java.callInt(words, Java.method(JavaAPI.textLayout, "getWidth", "()I"))
        }
    }

    /// Whether the view draws cut to bounds of its own.
    @MainActor
    private static func cuts(_ view: AndroidView) -> Bool {
        Java.frame { Java.callObject(view.reference, Java.method(JavaAPI.view, "getClipBounds", "()Landroid/graphics/Rect;")) != nil }
    }

    /// A label filling a stack whose width travels lays its words out at the width the stack is bound for: the
    /// stack lays its children out there, its own place traveling around them - the words never break onto a second
    /// line on the way, as the Popover sample's did as its popover closed.
    func testALabelInAStackThatTravelsKeepsItsWordsOnOneLine() throws {
        try onMainActor {
            let clock = DriverClock()
            let open = State(wrappedValue: true)
            let host = AndroidRuntime.running(clock: clock) { SaidPage(open: open) }
            host.layOut()
            let said = try XCTUnwrap(host.view(id: .named("said")))
            let stack = try XCTUnwrap(host.view(id: .named("stack")))
            let line = said.frame.height

            open.wrappedValue = false
            host.runtime.pump.turn()
            host.layOut()
            var (heights, widths) = ([said.frame.height], [stack.frame.width])
            for now in stride(from: 50, through: 800, by: 50) {
                clock.now = Double(now)
                host.frame()
                host.layOut()
                heights.append(said.frame.height)
                widths.append(stack.frame.width)
            }

            XCTAssertTrue(widths.contains { $0 > widths[0] + 1 && $0 < widths[widths.count - 1] - 1 }, "\(widths)")
            XCTAssertEqual(heights.max() ?? 0, line, "one line all the way: \(heights)")
        }
    }

    /// Two pixels a point: a row 40 points down stands at 80 pixels.
    func testAChildAPatchMovesTravelsToItsNewPlace() throws {
        try onMainActor {
            let clock = DriverClock()
            let host = AndroidRuntime.bare(clock: clock)
            host.apply(Self.stack(["a", "b"]))
            let layout = try XCTUnwrap(host.view(id: .named("stack")))
            let moved = try XCTUnwrap(host.view(id: .named("b")))
            layout.layOut(width: 600, height: 400)
            XCTAssertEqual(moved.frame.y, 80, "the first arrangement is an arrival")

            host.apply(Self.stack(["b", "a"]))
            layout.layOut(width: 600, height: 400)
            XCTAssertEqual(moved.frame.y, 80, "a child starts from where it stood")

            clock.now = 100
            host.frame()
            XCTAssertEqual(moved.frame.y, 40, "halfway through a linear 200 ms animation")

            clock.now = 200
            host.frame()
            XCTAssertEqual(moved.frame.y, 0, "and it lands exactly")
            XCTAssertFalse(host.runtime.animator.isMoving)
        }
    }

    func testAChildThatJoinsAStandingStackFadesIn() throws {
        try onMainActor {
            let clock = DriverClock()
            let host = AndroidRuntime.bare(clock: clock)
            host.apply(Self.stack(["a"]))
            let layout = try XCTUnwrap(host.view(id: .named("stack")))
            layout.layOut(width: 600, height: 400)

            host.apply(Self.stack(["a", "b"]))
            layout.layOut(width: 600, height: 400)
            let joined = try XCTUnwrap(host.view(id: .named("b")))
            XCTAssertEqual(joined.opacity, 0, accuracy: 1e-6)

            clock.now = 100
            host.frame()
            XCTAssertEqual(joined.opacity, 0.5, accuracy: 1e-6)

            clock.now = 200
            host.frame()
            XCTAssertEqual(joined.opacity, 1, accuracy: 1e-6)
        }
    }

    func testWithLessMotionEveryChildArrives() throws {
        try onMainActor {
            let host = AndroidRuntime.bare(clock: DriverClock(), reducesMotion: true)
            host.apply(Self.stack(["a", "b"]))
            let layout = try XCTUnwrap(host.view(id: .named("stack")))
            layout.layOut(width: 600, height: 400)

            host.apply(Self.stack(["b", "a"]))
            layout.layOut(width: 600, height: 400)

            XCTAssertEqual(try XCTUnwrap(host.view(id: .named("b"))).frame.y, 0)
            XCTAssertFalse(host.runtime.animator.isMoving)
        }
    }

    /// The hidden row fades where it stands, keeping its room; once it has gone, the row below travels up.
    func testAStackClosesOverARowOnceItsFadeLands() throws {
        try onMainActor {
            let clock = DriverClock()
            let host = AndroidRuntime.bare(clock: clock)
            host.apply(Self.stack(["first", "second"]))
            let layout = try XCTUnwrap(host.view(id: .named("stack")))
            let first = try XCTUnwrap(host.view(id: .named("first")))
            let second = try XCTUnwrap(host.view(id: .named("second")))
            layout.layOut(width: 600, height: 400)
            XCTAssertEqual(second.frame.y, 80)

            host.apply(Self.stack(["first", "second"], hidden: ["first"]))
            layout.layOut(width: 600, height: 400)
            XCTAssertTrue(first.isShown, "still there, on its way out")

            clock.now = 50
            host.frame()
            XCTAssertEqual(first.opacity, 0.5, accuracy: 1e-6)
            XCTAssertEqual(second.frame.y, 80)

            clock.now = 100
            host.frame()
            layout.layOut(width: 600, height: 400)
            XCTAssertFalse(first.isShown, "gone when the fade landed")
            XCTAssertEqual(first.opacity, 1, accuracy: 1e-6, "at the opacity the tree describes")
            XCTAssertEqual(second.frame.y, 80, "the row below starts once it has gone")

            clock.now = 200
            host.frame()
            XCTAssertEqual(second.frame.y, 40, "and travels into its place")

            clock.now = 300
            host.frame()
            XCTAssertEqual(second.frame.y, 0)
        }
    }

    func testARowShownAgainMidFadeComesBackFromWhereItStands() throws {
        try onMainActor {
            let clock = DriverClock()
            let host = AndroidRuntime.bare(clock: clock)
            host.apply(Self.stack(["first", "second"]))
            let layout = try XCTUnwrap(host.view(id: .named("stack")))
            let first = try XCTUnwrap(host.view(id: .named("first")))
            layout.layOut(width: 600, height: 400)

            host.apply(Self.stack(["first", "second"], hidden: ["first"]))
            clock.now = 50
            host.frame()
            host.apply(Self.stack(["first", "second"]))
            XCTAssertEqual(first.opacity, 0.5, accuracy: 1e-6, "up again from where the fade reached")

            clock.now = 150
            host.frame()
            XCTAssertEqual(first.opacity, 1, accuracy: 1e-6)
            XCTAssertTrue(first.isShown, "and never gone")
        }
    }
}
