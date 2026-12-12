// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIWinUI
@testable import StateUIWinUIDriver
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
            .horizontalAlignment(.start)
            .id("stack")
        }
        .motionLaw(.eased(.milliseconds(400), curve: .linear))
        .verticalAlignment(.start)
    }
}

/// A stack's children travel to the places a patch gives them; one that joins fades in, one hidden fades out first.
final class WinUILayoutMotionTests: XCTestCase {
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

    /// A label filling a stack whose width travels lays its words out at the width the stack is bound for: the
    /// stack lays its children out there, its own place traveling around them - measured at both widths in one
    /// pass, the words broke onto a second line and back, and WinUI's layout never settled.
    func testALabelInAStackThatTravelsKeepsItsWordsOnOneLine() throws {
        try onUIThread {
            let clock = DriverClock()
            let open = State(wrappedValue: true)
            let host = WinUIRuntime.running(clock: clock) { SaidPage(open: open) }
            let said = try XCTUnwrap(host.view(id: .named("said")))
            let stack = try XCTUnwrap(host.view(id: .named("stack")))
            let line = said.laidOutFrame.height

            open.wrappedValue = false
            host.runtime.pump.turn()
            host.layOut()
            var (heights, widths) = ([said.laidOutFrame.height], [stack.laidOutFrame.width])
            for now in stride(from: 50, through: 800, by: 50) {
                clock.now = Double(now)
                host.frame()
                heights.append(said.laidOutFrame.height)
                widths.append(stack.laidOutFrame.width)
            }

            XCTAssertTrue(widths.contains { $0 > widths[0] + 1 && $0 < widths[widths.count - 1] - 1 }, "\(widths)")
            XCTAssertEqual(heights.max() ?? 0, line, accuracy: 0.5, "one line all the way: \(heights)")
        }
    }

    func testAChildAPatchMovesTravelsToItsNewPlace() throws {
        try onUIThread {
            let clock = DriverClock()
            let host = WinUIRuntime.bare(clock: clock)
            host.apply(Self.stack(["a", "b"]))
            let moved = try XCTUnwrap(host.view(id: .named("b")))
            host.layOut()
            XCTAssertEqual(moved.frame.y, 40, "the first arrangement is an arrival")

            host.apply(Self.stack(["b", "a"]))
            host.layOut()
            XCTAssertEqual(moved.frame.y, 40, "a child starts from where it stood")

            clock.now = 100
            host.frame()
            XCTAssertEqual(moved.frame.y, 20, "halfway through a linear 200 ms animation")

            clock.now = 200
            host.frame()
            XCTAssertEqual(moved.frame.y, 0, "and it lands exactly")
            XCTAssertFalse(host.runtime.animator.isMoving)
        }
    }

    func testAChildThatJoinsAStandingStackFadesIn() throws {
        try onUIThread {
            let clock = DriverClock()
            let host = WinUIRuntime.bare(clock: clock)
            host.apply(Self.stack(["a"]))
            host.layOut()

            host.apply(Self.stack(["a", "b"]))
            host.layOut()
            let joined = try XCTUnwrap(host.view(id: .named("b")))
            XCTAssertEqual(joined.drawnOpacity, 0, accuracy: 1e-6)

            clock.now = 100
            host.frame()
            XCTAssertEqual(joined.drawnOpacity, 0.5, accuracy: 1e-6)

            clock.now = 200
            host.frame()
            XCTAssertEqual(joined.drawnOpacity, 1, accuracy: 1e-6)
        }
    }

    /// A row leaving a standing stack by its exit stays drawn where it stood - held by its stack still, fading as
    /// its effect says - while the row below it closes over its place; as the exit lands the stack holds it no
    /// more.
    func testARowLeavingByItsExitIsDrawnUntilItLands() throws {
        try onUIThread {
            let clock = DriverClock()
            let host = WinUIRuntime.bare(clock: clock)
            let leaving = Transition(enter: .identity, exit: .opacity.combined(with: .translation(x: 40)))
            let law = HostLayoutMotion(law: .eased(.milliseconds(200), curve: .linear), lanes: .all)
            func rows(_ order: [String]) -> HostPatch {
                var stack = HostPatch(id: .named("stack"), type: .stack)
                stack.layoutMotion = law
                stack.children = .arranged(order.map { name in
                    var row = HostPatch(id: .named(name), type: .text)
                    row.properties = [
                        .text: .string(name), VisualElementContract.width.token: .number(100),
                        VisualElementContract.height.token: .number(40),
                    ]
                    if name == "b" { row.properties[.transition] = leaving.memberValue }
                    row.layoutMotion = law
                    return row
                })
                return stack
            }
            host.apply(rows(["a", "b", "c"]))
            host.layOut()
            let layout = try XCTUnwrap(host.view(id: .named("stack")) as? WinUILayoutView)
            let gone = try XCTUnwrap(host.view(id: .named("b")))
            let below = try XCTUnwrap(host.view(id: .named("c")))
            XCTAssertEqual(below.frame.y, 80)

            host.apply(rows(["a", "c"]))
            host.layOut()
            XCTAssertTrue(layout.leaving.contains { $0 === gone }, "still held by its stack")
            XCTAssertEqual(gone.frame.y, 40, "where it stood")

            clock.now = 100
            host.frame()
            XCTAssertEqual(gone.drawnOpacity, 0.5, accuracy: 1e-6, "half way out")
            XCTAssertEqual(gone.frame.y, 40, "no layout places it any more")
            XCTAssertEqual(below.frame.y, 60, "the row below closes meanwhile")

            clock.now = 200
            host.frame()
            host.layOut()
            XCTAssertTrue(layout.leaving.isEmpty, "held no more as its exit lands")
            XCTAssertEqual(below.frame.y, 40, "and the row below stands in its place")
        }
    }

    func testWithLessMotionEveryChildArrives() throws {
        try onUIThread {
            let host = WinUIRuntime.bare(clock: DriverClock(), reducesMotion: true)
            host.apply(Self.stack(["a", "b"]))
            host.layOut()

            host.apply(Self.stack(["b", "a"]))
            host.layOut()

            XCTAssertEqual(try XCTUnwrap(host.view(id: .named("b"))).frame.y, 0)
            XCTAssertFalse(host.runtime.animator.isMoving)
        }
    }

    /// The hidden row fades where it stands, keeping its room; once it has gone, the row below travels up.
    func testAStackClosesOverARowOnceItsFadeLands() throws {
        try onUIThread {
            let clock = DriverClock()
            let host = WinUIRuntime.bare(clock: clock)
            host.apply(Self.stack(["first", "second"]))
            let first = try XCTUnwrap(host.view(id: .named("first")))
            let second = try XCTUnwrap(host.view(id: .named("second")))
            host.layOut()
            XCTAssertEqual(second.frame.y, 40)

            host.apply(Self.stack(["first", "second"], hidden: ["first"]))
            host.layOut()
            XCTAssertTrue(first.isShown, "still there, on its way out")

            clock.now = 50
            host.frame()
            XCTAssertEqual(first.drawnOpacity, 0.5, accuracy: 1e-6)
            XCTAssertEqual(second.frame.y, 40)

            clock.now = 100
            host.frame()
            XCTAssertFalse(first.isShown, "gone when the fade landed")
            XCTAssertEqual(first.drawnOpacity, 1, accuracy: 1e-6, "at the opacity the tree describes")
            XCTAssertEqual(second.frame.y, 40, "the row below starts once it has gone")

            clock.now = 200
            host.frame()
            XCTAssertEqual(second.frame.y, 20, "and travels into its place")

            clock.now = 300
            host.frame()
            XCTAssertEqual(second.frame.y, 0)
        }
    }

    func testARowShownAgainMidFadeComesBackFromWhereItStands() throws {
        try onUIThread {
            let clock = DriverClock()
            let host = WinUIRuntime.bare(clock: clock)
            host.apply(Self.stack(["first", "second"]))
            let first = try XCTUnwrap(host.view(id: .named("first")))
            host.layOut()

            host.apply(Self.stack(["first", "second"], hidden: ["first"]))
            clock.now = 50
            host.frame()
            host.apply(Self.stack(["first", "second"]))
            XCTAssertEqual(first.drawnOpacity, 0.5, accuracy: 1e-6, "up again from where the fade reached")

            clock.now = 150
            host.frame()
            XCTAssertEqual(first.drawnOpacity, 1, accuracy: 1e-6)
            XCTAssertTrue(first.isShown, "and never gone")
        }
    }

    /// A button whose new words need more than its box shows them at once, laid out for the box it is bound for and
    /// standing in its middle while the box grows - its padding with them, the box cutting them at its edge - and as
    /// it lands.
    func testAButtonsGrownWordsShowAtOnceInItsGrowingBox() throws {
        try onUIThread {
            let clock = DriverClock()
            let on = State(wrappedValue: true)
            let host = WinUIRuntime.running(clock: clock) { SwitchedPage(on: on) }
            host.layOut()
            let button = try XCTUnwrap(host.views(WinUIButtonView.self).first)
            let stack = try XCTUnwrap(host.views(WinUIStackView.self).first)
            let start = button.placedFrame.width

            on.wrappedValue = false
            host.runtime.pump.turn()
            host.layOut()
            clock.now += 30
            host.frame()
            host.layOut()
            let early = button.placedFrame.width
            clock.now += 70
            host.frame()
            host.layOut()
            let (box, said, words) = (button.placedFrame, button.text, button.laidOutWords)
            let measured = button.measure(width: nil, height: nil)
            let rows = Array(stride(from: box.y + box.height * 0.3, through: box.y + box.height * 0.7, by: 1))
            let band = { (side: Double) in rows.flatMap { y in (1...4).map { (box.x + side * Double($0), y) } } }
            let drawn = stack.pixels(at: [(box.x + box.width / 2, box.y + 3)] + band(-1) + band(1))
            let (face, outside, inside) = (drawn[0], drawn[1...(4 * rows.count)], drawn[(4 * rows.count + 1)...])
            clock.now += 100
            host.frame()
            host.layOut()

            XCTAssertEqual(said, "Switched off for the night", "midway, its new words")
            XCTAssertLessThan(early, box.width - 10, "on its way where it stands between pixels")
            XCTAssertEqual(box.width, (start + button.placedFrame.width) / 2, accuracy: 1, "in a box halfway grown")
            XCTAssertTrue(measured == button.measure(width: nil, height: nil), "measured on the way as it lands")
            XCTAssertEqual(words.width, button.laidOutWords.width, accuracy: 0.5, "laid out as they land")
            XCTAssertLessThan(words.x, 0, "reaching past the box's start")
            XCTAssertEqual(Set(outside), [Self.page], "cut at the box's edge")
            XCTAssertTrue(inside.contains { Self.differs($0, from: face) }, "and shown inside it, its padding too")
            XCTAssertGreaterThan(button.laidOutWords.x, 0, "standing inside the box as it lands")
        }
    }

    /// A 180-wide button whose words come to wrap grows its height the whole way, and shrinks the whole way back
    /// once they are cut short again - standing then with its words ending inside its box, never past its edge.
    func testAButtonWhoseWordsComeToWrapTravelsAndCutsThemShortInside() throws {
        try onUIThread {
            let clock = DriverClock()
            let wraps = State(wrappedValue: false)
            let host = WinUIRuntime.running(clock: clock) { WrappingPage(wraps: wraps) }
            host.layOut()
            let button = try XCTUnwrap(host.views(WinUIButtonView.self).first)
            let first = button.laidOutWords
            var stood = button.placedFrame.height

            for (wrap, name) in [(true, "wrapping"), (false, "cut short")] {
                wraps.wrappedValue = wrap
                host.runtime.pump.turn()
                host.layOut()
                clock.now += 100
                host.frame()
                host.layOut()
                let midway = button.placedFrame.height
                clock.now += 200
                host.frame()
                host.layOut()
                let rests = button.placedFrame.height

                XCTAssertGreaterThan(abs(rests - stood), 10, "\(name), its height changed")
                XCTAssertEqual(midway, (stood + rests) / 2, accuracy: 1, "\(name), halfway its box halfway: \(stood) to \(rests)")
                stood = rests
            }
            let (box, words) = (button.placedFrame, button.laidOutWords)
            XCTAssertLessThanOrEqual(first.x + first.width, box.width + 0.5, "cut short first, its words end inside: \(first)")
            XCTAssertLessThanOrEqual(words.x + words.width, box.width + 0.5, "cut short again, its words end inside: \(words)")
        }
    }

    /// A label whose centered words lengthen has them laid out once, at the width it is bound for, standing in the
    /// middle of its box as the box travels its own width - cut at both its edges, where WinUI alone would stand
    /// them at its start - and is measured on the way as it stands.
    func testATextsWordsStandAtTheWidthItTravelsTo() throws {
        try onUIThread {
            let clock = DriverClock()
            let host = WinUIRuntime.running(clock: clock) { LengtheningPage() }
            host.layOut()
            let label = try XCTUnwrap(host.views(WinUITextView.self).first)
            let stack = try XCTUnwrap(host.views(WinUIStackView.self).first)
            let start = label.placedFrame.width

            try XCTUnwrap(host.views(WinUIButtonView.self).first).invoke()
            host.runtime.pump.turn()
            host.layOut()
            clock.now += 100
            host.frame()
            host.layOut()
            let (box, words, measured) = (label.placedFrame, label.laidOutWords, label.measure(width: nil, height: nil))
            let rows = Array(stride(from: box.y + 2, through: box.y + box.height - 2, by: 1))
            let past = rows.flatMap { y in (1...4).flatMap { [(box.x - Double($0), y), (box.x + box.width + Double($0), y)] } }
            let drawn = stack.pixels(at: [(box.x + box.width - 1, box.y + 1), (290, box.y + 1)] + past)
            clock.now += 200
            host.frame()
            host.layOut()

            XCTAssertEqual(box.width, (start + label.placedFrame.width) / 2, accuracy: 1, "its box halfway")
            XCTAssertEqual(words.width, label.laidOutWords.width, accuracy: 0.5, "its words laid out where it is bound")
            XCTAssertGreaterThan(words.width, box.width + 8, "wider than its box on the way")
            XCTAssertEqual(words.x, (box.width - words.width) / 2, accuracy: 1, "standing in its middle")
            XCTAssertEqual(drawn[0], 0xFFFF_0000, "its box drawn to its end")
            XCTAssertEqual(Set(drawn.dropFirst(2)), [drawn[1]], "the words cut at its edges")
            XCTAssertTrue(measured == label.measure(width: nil, height: nil), "measured on the way as it stands")
        }
    }

    /// The color the page shows around a button: its stack's.
    private static let page: UInt32 = 0xFF00_FF00

    /// Whether two colors differ in any channel by more than a quarter.
    private static func differs(_ one: UInt32, from other: UInt32) -> Bool {
        [0, 8, 16].contains { shift in abs(Int((one >> shift) & 0xFF) - Int((other >> shift) & 0xFF)) > 0x40 }
    }
}

/// A button whose words a state lengthens, in the middle of a stack whose children travel for 200 ms.
private struct SwitchedPage: View {
    let on: State<Bool>

    var body: some View {
        VStack {
            Button(on.wrappedValue ? "On" : "Switched off for the night").horizontalAlignment(.center)
        }
        .motionLaw(.eased(.milliseconds(200), curve: .linear))
        .width(300)
        .verticalAlignment(.start)
        .background(Color(hex: 0x00FF00))
    }
}

/// A 180-wide button of long words, wrapped or cut short as `wraps` says, in a stack whose children travel for 200 ms.
private struct WrappingPage: View {
    let wraps: State<Bool>

    var body: some View {
        VStack {
            Button("Words enough to stand on more than one line")
                .lineBreak(wraps.wrappedValue ? .wordWrap : .tailTruncation)
                .width(180)
                .horizontalAlignment(.center)
        }
        .motionLaw(.eased(.milliseconds(200), curve: .linear))
        .width(300)
        .verticalAlignment(.start)
    }
}

/// A label on red, its words centered, lengthened by a button, in a stack whose children travel for 200 ms.
private struct LengtheningPage: View {
    @State private var long = false

    var body: some View {
        VStack {
            Text(long ? "Text & typing" : "Text").horizontalTextAlignment(.center).background(.red)
                .horizontalAlignment(.center)
            Button("Longer") { long = true }
        }
        .motionLaw(.eased(.milliseconds(200), curve: .linear))
        .width(300)
        .horizontalAlignment(.start)
        .verticalAlignment(.start)
    }
}
