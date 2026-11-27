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
                Text(open.wrappedValue ? "The popover shows" : "The popover is closed").fontSize(13).id("said")
            }
            .horizontalAlignment(.start)
            .id("stack")
        }
        .motionLaw(.eased(.milliseconds(400), curve: .linear))
        .verticalAlignment(.start)
    }
}

/// A stack's children travel to the places a patch gives them; one that joins fades in, one hidden fades out first.
final class AndroidLayoutMotionTests: XCTestCase {
    static var allTests: [(String, (AndroidLayoutMotionTests) -> () throws -> Void)] {
        [
            ("testATextsWordsStandAtTheWidthItTravelsTo", testATextsWordsStandAtTheWidthItTravelsTo),
            ("testAButtonsGrownWordsShowOnceItsBoxHoldsThem", testAButtonsGrownWordsShowOnceItsBoxHoldsThem),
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
        var stack = HostPatch(id: .named("stack"), type: .vStack)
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
                var stack = HostPatch(id: .named("stack"), type: .vStack)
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

    /// A label whose width travels lays its words out at the width it is bound for: midway, its view is already as
    /// wide as it lands, so words that fit there on one line never break at the widths its place passes through.
    func testATextsWordsStandAtTheWidthItTravelsTo() throws {
        try onMainActor {
            func caption(_ text: String) -> HostPatch {
                var stack = HostPatch(id: .named("stack"), type: .vStack)
                stack.layoutMotion = HostLayoutMotion(law: .eased(.milliseconds(200), curve: .linear), lanes: .all)
                var label = HostPatch(id: .named("caption"), type: .text)
                label.properties = [.text: .string(text), .horizontalAlignment: .enumeration(Alignment.start.rawValue)]
                stack.children = .arranged([label])
                return stack
            }
            let clock = DriverClock()
            let host = AndroidRuntime.bare(clock: clock)
            host.apply(caption("Text"))
            let layout = try XCTUnwrap(host.view(id: .named("stack")))
            let label = try XCTUnwrap(host.view(id: .named("caption")))
            layout.layOut(width: 600, height: 400)
            let start = label.frame.width

            host.apply(caption("Text & typing"))
            layout.layOut(width: 600, height: 400)
            clock.now = 100
            host.frame()
            let midway = label.frame.width
            clock.now = 200
            host.frame()

            XCTAssertGreaterThan(label.frame.width, start + 2, "the caption grew")
            XCTAssertEqual(midway, label.frame.width, "its words at the width it is bound for")
        }
    }

    /// A button whose new words need more than its box keeps showing its former words while the box grows, and
    /// shows the new ones as it lands.
    func testAButtonsGrownWordsShowOnceItsBoxHoldsThem() throws {
        try onMainActor {
            func row(_ words: String) -> HostPatch {
                var stack = HostPatch(id: .named("stack"), type: .vStack)
                stack.layoutMotion = HostLayoutMotion(law: .eased(.milliseconds(200), curve: .linear), lanes: .all)
                var button = HostPatch(id: .named("toggle"), type: .button)
                button.properties = [
                    .text: .string(words), .horizontalAlignment: .enumeration(Alignment.center.rawValue),
                ]
                stack.children = .arranged([button])
                return stack
            }
            let clock = DriverClock()
            let host = AndroidRuntime.bare(clock: clock)
            host.apply(row("On"))
            let layout = try XCTUnwrap(host.view(id: .named("stack")))
            let button = try XCTUnwrap(host.view(id: .named("toggle")) as? AndroidButtonView)
            layout.layOut(width: 600, height: 400)
            let start = button.frame.width

            host.apply(row("Switched off"))
            layout.layOut(width: 600, height: 400)
            clock.now = 100
            host.frame()
            let (midway, saidMidway) = (button.frame.width, button.text)
            clock.now = 200
            host.frame()

            XCTAssertEqual(saidMidway, "On", "midway, its former words")
            XCTAssertEqual(midway, (start + button.frame.width) / 2, accuracy: 1, "in a box halfway grown")
            XCTAssertEqual(button.text, "Switched off", "and the new ones as it lands")
            XCTAssertGreaterThan(button.frame.width, start + 10)
        }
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
