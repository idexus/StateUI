// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIUIKit
@_spi(Host) import StateUIConformance
import XCTest

/// A change that travels, as UIKit draws it frame by frame: the host layer walks the value, and the view stands where
/// the frame says.
@MainActor
final class UIKitMotionTests: XCTestCase {
    func testAToggleChangingIconsKeepsItsTitleAndImageAtTheirFinalSize() throws {
        let clock = DriverClock()
        let locked = State(wrappedValue: true)
        let host = UIKitRuntime.running(clock: clock) {
            HStack {
                Toggle(isOn: locked.projectedValue) {
                    Label("Lock", icon: locked.wrappedValue ? .lock : .unlock)
                }
                .kind(.button)
            }
            .motionLaw(.eased(.milliseconds(200), curve: .linear))
            .width(300).alignment(vertical: .top)
        }
        defer { host.finish() }
        let button = try XCTUnwrap(host.views(UIKitToggleButtonView.self).first)
        for (index, on) in [false, true].enumerated() {
            let start = button.bounds.width
            locked.wrappedValue = on
            host.runtime.pump.turn()
            host.layOut()
            var frames: [(box: CGFloat, title: CGSize, icon: CGSize)] = []
            for time in stride(from: 20, through: 200, by: 20) {
                clock.now = Double(200 * index + time)
                host.frame()
                host.layOut()
                button.layoutIfNeeded()
                let title = try XCTUnwrap(button.titleLabel)
                let icon = try XCTUnwrap(button.imageView)
                frames.append((button.bounds.width, title.bounds.size, icon.bounds.size))
            }
            let end = try XCTUnwrap(frames.last)
            XCTAssertGreaterThan(abs(start - end.box), 1)
            XCTAssertEqual(frames[4].box, (start + end.box) / 2, accuracy: 1)
            XCTAssertTrue(frames.allSatisfy { $0.title == end.title }, "title sizes \(frames.map(\.title))")
            XCTAssertTrue(frames.allSatisfy { $0.icon == end.icon }, "icon sizes \(frames.map(\.icon))")
        }
    }

    /// A label whose width travels has its words laid out once, at the width it is bound for, standing in its box as
    /// the box stands - the box travels its own width and cuts them - and stands them itself once it lands.
    /// Its ground is drawn, so its box cuts its words on the way; a text drawing none stands them whole.
    @MainActor
    func testATextsWordsStandAtTheWidthItTravelsTo() throws {
        let clock = DriverClock()
        let long = State(wrappedValue: false)
        let host = UIKitRuntime.running(clock: clock) {
            VStack {
                Text(long.wrappedValue ? "Text & typing" : "Text").background(.red).alignment(horizontal: .start).id("caption")
            }
            .motionLaw(.eased(.milliseconds(200), curve: .linear))
            .width(300)
            .alignment(horizontal: .start, vertical: .top)
        }
        defer { host.finish() }
        let label = try XCTUnwrap(Self.view(of: "caption", in: host) as? UIKitTextView)
        let start = label.bounds.width

        long.wrappedValue = true
        host.runtime.pump.turn()
        host.layOut()
        clock.now = 100
        host.frame()
        host.layOut()
        let (midway, framedMidway) = (label.bounds.width, label.wordsFrame)
        clock.now = 200
        host.frame()
        host.layOut()

        XCTAssertGreaterThan(label.bounds.width, start + 1, "the caption grew")
        XCTAssertEqual(midway, (start + label.bounds.width) / 2, accuracy: 1, "its box halfway")
        XCTAssertEqual(framedMidway?.width ?? 0, label.bounds.width, accuracy: 0.5, "its words at the width it is bound for")
        XCTAssertEqual(framedMidway?.minX ?? -1, 0, accuracy: 0.5, "standing at the box's start")
        XCTAssertNil(label.wordsFrame, "and standing as it lands")
    }

    /// A button whose new words need more than its box shows them at once, laid out for the box it is bound for and
    /// standing in its middle while the box grows - cut by it, never on a second line - and as it lands.
    @MainActor
    func testAButtonsGrownWordsShowAtOnceInItsGrowingBox() throws {
        let clock = DriverClock()
        let enabled = State(wrappedValue: true)
        let host = UIKitRuntime.running(clock: clock) {
            VStack {
                Button(enabled.wrappedValue ? "On" : "Switched off").alignment(horizontal: .center).id("button")
            }
            .motionLaw(.eased(.milliseconds(200), curve: .linear))
            .width(300)
            .alignment(vertical: .top)
        }
        defer { host.finish() }
        let button = try XCTUnwrap(Self.view(of: "button", in: host) as? UIKitButtonView)
        let start = button.bounds.width

        enabled.wrappedValue = false
        host.runtime.pump.turn()
        host.layOut()
        let natural = button.sizeThatFits(CGSize(width: 300, height: CGFloat.greatestFiniteMagnitude))
        clock.now = 100
        host.frame()
        XCTAssertEqual(
            button.sizeThatFits(CGSize(width: 300, height: CGFloat.greatestFiniteMagnitude)), natural,
            "measured on the way as it stands with no words' frame - to the pixel, or a layout would land it there")
        host.layOut()
        button.layoutIfNeeded()
        let (midway, saidMidway) = (button.bounds.width, button.configuration?.title)
        let wordsMidway = button.titleLabel.map { $0.convert($0.bounds, to: button) }
        clock.now = 200
        host.frame()
        host.layOut()
        button.layoutIfNeeded()
        let wordsLanded = button.titleLabel?.bounds.width ?? 0

        XCTAssertEqual(saidMidway, "Switched off", "midway, its new words")
        XCTAssertEqual(midway, (start + button.bounds.width) / 2, accuracy: 1, "in a box halfway grown")
        XCTAssertEqual(wordsMidway?.width ?? 0, wordsLanded, accuracy: 1, "laid out as they land, on one line")
        XCTAssertEqual(wordsMidway?.midX ?? 0, midway / 2, accuracy: 1, "standing in the middle of the box")
        XCTAssertNil(button.wordsFrame, "and standing as it lands")
        XCTAssertEqual(button.configuration?.title, "Switched off")
        XCTAssertGreaterThan(button.bounds.width, start + 10)
    }

    /// A BUTTON'S FRAMED WORDS HAVE THE ROOM THEY WERE LAID OUT FOR: while its words' frame stands, the room inside its
    /// insets is never less than the frame less the button's padding - on whole pixels, however far the box stands
    /// past the frame or short of it - so the words never break onto a line the frame did not lay out.
    @MainActor
    func testAButtonsFramedWordsHaveTheRoomTheyWereLaidOutFor() throws {
        let host = UIKitRuntime.running {
            VStack { Button {} label: { Label("Media", icon: .home) }.id("button") }.alignment(vertical: .top)
        }
        defer { host.finish() }
        let button = try XCTUnwrap(Self.view(of: "button", in: host) as? UIKitButtonView)
        host.layOut()
        let natural = button.sizeThatFits(CGSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude))
        let padding = try XCTUnwrap(button.configuration?.contentInsets)
        let laidOut = natural.width - padding.leading - padding.trailing
        for step in -60...60 {
            let excess = Double(step) / 20
            button.bounds = CGRect(x: 0, y: 0, width: natural.width + excess, height: natural.height)
            button.wordsFrame = CGRect(x: excess / 2, y: 0, width: natural.width, height: natural.height)
            let insets = try XCTUnwrap(button.configuration?.contentInsets)
            let room = button.bounds.width - insets.leading - insets.trailing
            XCTAssertGreaterThanOrEqual(room, laidOut - 1e-9, "the box \(excess) past its frame")
        }
        button.wordsFrame = nil
    }

    /// A button whose room widens around words that already fit grows its box the whole way - a button taking a
    /// wider cell, midway between the width it stood at and the one it lands at.
    @MainActor
    func testAButtonTakingAWiderRoomGrowsTheWholeWay() throws {
        let clock = DriverClock()
        let filling = State(wrappedValue: false)
        let host = UIKitRuntime.running(clock: clock) {
            VStack {
                Button("Details").alignment(horizontal: filling.wrappedValue ? .fill : .center).id("button")
            }
            .motionLaw(.eased(.milliseconds(200), curve: .linear))
            .width(300)
            .alignment(vertical: .top)
        }
        defer { host.finish() }
        let button = try XCTUnwrap(Self.view(of: "button", in: host))
        let start = button.bounds.width

        filling.wrappedValue = true
        host.runtime.pump.turn()
        host.layOut()
        clock.now = 100
        host.frame()
        host.layOut()
        let midway = button.bounds.width
        clock.now = 200
        host.frame()
        host.layOut()

        XCTAssertEqual(button.bounds.width, 300, accuracy: 0.5, "it lands filling the stack")
        XCTAssertEqual(midway, (start + 300) / 2, accuracy: 1, "halfway, its box halfway: started at \(start)")
    }

    /// A rectangle whose fill and width change under a motion stands halfway at half its time, and lands - the
    /// Gallery's Motion sample.
    @MainActor
    func testAColorAndAWidthTravelHalfwayAndLand() throws {
        let clock = DriverClock()
        let wide = State(wrappedValue: false)
        let host = UIKitRuntime.running(clock: clock) {
            VStack {
                Rectangle()
                    .fill(wide.wrappedValue ? Color(red: 255, green: 0, blue: 0) : Color(red: 0, green: 0, blue: 255))
                    .width(wide.wrappedValue ? 300 : 100)
                    .height(60)
                    .alignment(horizontal: .start)
                    .motionLaw(.eased(.milliseconds(1000), curve: .linear))
                    .id("box")
            }
        }
        defer { host.finish() }
        let box = try XCTUnwrap(Self.view(of: "box", in: host) as? UIKitShapeView)
        XCTAssertEqual(box.bounds.width, 100, accuracy: 0.5)

        wide.wrappedValue = true
        host.runtime.pump.turn()
        clock.now = 500
        host.frame()
        host.layOut()
        XCTAssertEqual(box.bounds.width, 200, accuracy: 1, "halfway across")
        let halfway = try XCTUnwrap(Self.components(of: box))
        XCTAssertEqual(halfway.red, 0.5, accuracy: 0.05, "halfway to red")
        XCTAssertEqual(halfway.blue, 0.5, accuracy: 0.05, "halfway from blue")

        clock.now = 1000
        host.frame()
        host.layOut()
        XCTAssertEqual(box.bounds.width, 300, accuracy: 0.5, "landed")
        XCTAssertEqual(try XCTUnwrap(Self.components(of: box)).red, 1, accuracy: 0.01)
    }

    /// A row leaving a standing stack by its exit stays drawn where it stood - a subview still, taking no touch,
    /// fading as its effect says - while the row below it closes over its place; as the exit lands it is gone.
    @MainActor
    func testARowLeavingByItsExitIsDrawnUntilItLands() throws {
        let clock = DriverClock()
        let shown = State(wrappedValue: true)
        let host = UIKitRuntime.running(clock: clock) {
            VStack {
                if shown.wrappedValue {
                    Rectangle()
                        .fill(Color(red: 255, green: 0, blue: 0))
                        .height(40)
                        .transition(Transition(enter: .identity, exit: .opacity.combined(with: .translation(x: 40))))
                        .motionLaw(.eased(.milliseconds(1000), curve: .linear))
                        .id("leaving")
                }
                Rectangle()
                    .fill(Color(red: 0, green: 0, blue: 255))
                    .height(40)
                    .id("below")
            }
            .motionLaw(.eased(.milliseconds(1000), curve: .linear))
        }
        defer { host.finish() }
        host.layOut()
        let leaving = try XCTUnwrap(Self.view(of: "leaving", in: host))
        let below = try XCTUnwrap(Self.view(of: "below", in: host))
        let (stood, start) = (leaving.center, below.frame.minY)
        let holder = try XCTUnwrap(leaving.superview)

        shown.wrappedValue = false
        host.runtime.pump.turn()
        host.layOut()
        XCTAssertTrue(leaving.superview === holder, "still drawn in its stack")
        XCTAssertFalse(leaving.isUserInteractionEnabled, "and takes no touch")

        clock.now = 500
        host.frame()
        host.layOut()
        XCTAssertEqual(leaving.alpha, 0.5, accuracy: 0.05, "half way out")
        XCTAssertEqual(leaving.center, stood, "no layout places it any more")
        XCTAssertEqual(start - below.frame.minY, 20, accuracy: 2, "the row below closes meanwhile")

        clock.now = 1000
        host.frame()
        host.layOut()
        XCTAssertNil(leaving.superview, "gone as its exit lands")
        XCTAssertEqual(start - below.frame.minY, 40, accuracy: 1)
    }

    /// AN ITEM PUT BACK WHILE IT LEAVES STANDS ONCE: a list's item removed is drawn as it goes where its transition
    /// says; written again before it has gone, one view of it stands, going on from how the leaving one is drawn back
    /// to whole - a Put back pressed straight after a Remove.
    @MainActor
    func testAnItemPutBackWhileItLeavesStandsOnce() throws {
        let clock = DriverClock()
        let cards = State(wrappedValue: [2, 1])
        let host = UIKitRuntime.running(clock: clock) {
            VStack {
                ForEach(cards.wrappedValue) { number in
                    Text("Note \(number)")
                        .height(40)
                        .transition(.symmetric(.opacity.combined(with: .translation(y: 24))))
                        .motionLaw(.eased(.milliseconds(1000), curve: .linear))
                }
            }
        }
        defer { host.finish() }
        func drawn() -> [UILabel] {
            (TestScene.scene?.windows ?? []).flatMap(Self.labels(in:)).filter { $0.attributedText?.string == "Note 2" }
        }
        host.layOut()
        XCTAssertEqual(drawn().count, 1)

        cards.wrappedValue.removeFirst()
        host.runtime.pump.turn()
        clock.now = 400
        host.frame()
        host.layOut()
        XCTAssertEqual(drawn().first?.alpha ?? 0, 0.6, accuracy: 0.05, "on its way out")

        cards.wrappedValue.insert(2, at: 0)
        host.runtime.pump.turn()
        clock.now = 450
        host.frame()
        host.layOut()
        XCTAssertEqual(drawn().count, 1, "one view of it")
        XCTAssertEqual(drawn().first?.alpha ?? 0, 0.6, accuracy: 0.15, "going on from how it is drawn")

        clock.now = 2000
        host.frame()
        host.layOut()
        XCTAssertEqual(drawn().count, 1, "one view of it stands")
        XCTAssertEqual(drawn().first?.alpha ?? 0, 1, accuracy: 1e-6, "whole again")
    }

    /// Every label `view` holds, itself included.
    private static func labels(in view: UIView) -> [UILabel] {
        ((view as? UILabel).map { [$0] } ?? []) + view.subviews.flatMap(labels(in:))
    }

    /// A row joining a standing stack fades in while the row below it slides down to make room, both halfway at half
    /// their time.
    @MainActor
    func testARowJoiningFadesInWhileTheOneBelowSlides() throws {
        let clock = DriverClock()
        let joined = State(wrappedValue: false)
        let host = UIKitRuntime.running(clock: clock) {
            VStack {
                if joined.wrappedValue {
                    Rectangle()
                        .fill(Color(red: 255, green: 0, blue: 0))
                        .height(40)
                        .id("joining")
                }
                Rectangle()
                    .fill(Color(red: 0, green: 0, blue: 255))
                    .height(40)
                    .id("below")
            }
            .motionLaw(.eased(.milliseconds(1000), curve: .linear))
        }
        defer { host.finish() }
        let below = try XCTUnwrap(Self.view(of: "below", in: host))
        let start = below.frame.minY

        joined.wrappedValue = true
        host.runtime.pump.turn()
        host.layOut()
        clock.now = 500
        host.frame()
        host.layOut()
        let joining = try XCTUnwrap(Self.view(of: "joining", in: host))
        XCTAssertEqual(joining.alpha, 0.5, accuracy: 0.05, "halfway in")
        XCTAssertEqual(below.frame.minY - start, 20, accuracy: 2, "halfway down")

        clock.now = 1000
        host.frame()
        host.layOut()
        XCTAssertEqual(joining.alpha, 1, accuracy: 0.01)
        XCTAssertEqual(below.frame.minY - start, 40, accuracy: 1)
    }

    /// A row hidden fades where it stands, then its stack closes over it - and every layout around the stack follows
    /// the stack's new size: the view below the stack comes up as far as the row was tall.
    @MainActor
    func testARowFadedOutClosesEveryLayoutAroundIt() throws {
        let clock = DriverClock()
        let shown = State(wrappedValue: true)
        let host = UIKitRuntime.running(clock: clock) {
            VStack {
                VStack {
                    Rectangle()
                        .fill(Color(red: 255, green: 0, blue: 0))
                        .height(40)
                        .isVisible(shown.wrappedValue)
                    Rectangle()
                        .fill(Color(red: 0, green: 255, blue: 0))
                        .height(40)
                }
                .spacing(0)
                Rectangle()
                    .fill(Color(red: 0, green: 0, blue: 255))
                    .height(40)
                    .id("below")
            }
            .spacing(0)
            .motionLaw(.eased(.milliseconds(1000), curve: .linear))
        }
        defer { host.finish() }
        let below = try XCTUnwrap(Self.view(of: "below", in: host))
        let start = below.frame.minY

        shown.wrappedValue = false
        host.runtime.pump.turn()
        host.layOut()
        var risen: [Double] = []
        for now in stride(from: 250, through: 4000, by: 250) {
            clock.now = Double(now)
            host.frame()
            host.layOut()
            risen.append(start - below.frame.minY)
        }

        XCTAssertEqual(risen.last ?? 0, 40, accuracy: 1, "the view below the stack came up as the row went")
        XCTAssertTrue(risen.contains { $0 > 1 && $0 < 39 }, "on its way, not at once: \(risen)")
    }

    /// A label filling a stack whose width travels lays its words out at the width the stack is bound for: the
    /// stack lays its children out there, its own place traveling around them - the words never break onto a second
    /// line on the way, as the Popover sample's did as its popover closed.
    @MainActor
    func testALabelInAStackThatTravelsKeepsItsWordsOnOneLine() throws {
        let clock = DriverClock()
        let open = State(wrappedValue: true)
        let host = UIKitRuntime.running(clock: clock) {
            VStack {
                Text(open.wrappedValue ? "The popover shows" : "The popover is closed").font(.size(13)).id("said")
            }
            .alignment(horizontal: .start, vertical: .top)
        }
        defer { host.finish() }
        let said = try XCTUnwrap(Self.view(of: "said", in: host))
        let line = said.bounds.height

        open.wrappedValue = false
        host.runtime.pump.turn()
        host.layOut()
        var heights = [said.bounds.height]
        for now in stride(from: 50, through: 800, by: 50) {
            clock.now = Double(now)
            host.frame()
            host.layOut()
            heights.append(said.bounds.height)
        }

        XCTAssertEqual(heights.max() ?? 0, line, accuracy: 0.5, "one line all the way: \(heights)")
    }

    /// The fill the rectangle draws, as red, green and blue.
    @MainActor
    private static func components(of box: UIKitShapeView) -> (red: Double, green: Double, blue: Double)? {
        guard let fill = box.fillForTesting.lineColor else { return nil }
        var (red, green, blue, alpha) = (CGFloat(0), CGFloat(0), CGFloat(0), CGFloat(0))
        guard fill.getRed(&red, green: &green, blue: &blue, alpha: &alpha) else { return nil }
        return (red, green, blue)
    }

    /// The view of the element of `id` in the host's tree.
    @MainActor
    private static func view(of id: String, in host: UIKitRuntime) -> UIView? {
        func find(_ element: MountedElement) -> MountedElement? {
            element.id == .named(id) ? element : element.children.lazy.compactMap(find).first
        }
        return host.runtime.tree.root.flatMap(find).flatMap { ($0.native as? UIKitElement)?.view }
    }
}
