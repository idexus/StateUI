// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
import XCTest

/// A layout's children travel to the places a patch gives them, under the
/// layout's motion, and follow a room that moves with no patch behind it.
@MainActor
final class AppKitLayoutMotionTests: XCTestCase {
    @MainActor
    func testMeasurementOnlyNeverShowsBothVariants() throws {
        let compact = State(wrappedValue: true)
        let host = AppKitRuntime.running {
            let selected = compact.wrappedValue ? 0 : 1
            Layout([0, 1]) { index in
                Button("Choice \(index)") {}.id("choice.\(index)")
            } placements: { context in
                [0, 1].map { $0 == selected ? Placement(context.bounds) : .measureOnly }
            }.height(60)
        }
        defer { host.finish() }
        let content = try XCTUnwrap(host.windowsForTesting.first?.window?.contentView)
        for selected in [0, 1, 0] {
            compact.wrappedValue = selected == 0
            host.runtime.pump.turn()
            content.layoutSubtreeIfNeeded()
            host.runtime.displayCycle.frame(now: 0)
            for i in [0, 1] {
                let item = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("choice.\(i)")))
                let view = try XCTUnwrap((item.native as? AppKitElement)?.view)
                XCTAssertEqual(item.acceptsAction, i == selected)
                XCTAssertEqual(view.isHiddenOrHasHiddenAncestor, i != selected)
            }
        }
    }

    /// A vertical stack of 100-wide boxes, 40 tall unless `heights` says
    /// otherwise, in `order`.
    private func stack(
        _ order: [String],
        law: MotionLaw? = .eased(.milliseconds(200), curve: .linear),
        heights: [String: Double] = [:],
        watched: String? = nil
    ) -> HostPatch {
        var stack = HostPatch(id: .named("stack"), type: .stack)
        if let law { stack.layoutMotion = HostLayoutMotion(law: law, lanes: .all) }
        stack.children = .arranged(order.map { name in
            var box = HostPatch(id: .named(name), type: .rectangle)
            box.properties[VisualElementContract.width.token] = .number(100)
            box.properties[VisualElementContract.height.token] = .number(heights[name] ?? 40)
            if name == watched { box.events = .replace([.layoutFrameChanged: 7]) }
            return box
        })
        return stack
    }

    /// A label whose width travels has its words laid out once, at the width it is bound for, standing in its box
    /// as the box stands - the box travels its own width and cuts them - and stands them itself once it lands.
    /// Its ground is drawn, so its box cuts its words on the way; a text drawing none stands them whole.
    @MainActor
    func testATextsWordsStandAtTheWidthItTravelsTo() throws {
        var now = 0.0
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false,
            clock: { now },
            reducesMotion: { false })
        defer { host.finish() }

        func caption(_ text: String) -> HostPatch {
            var stack = HostPatch(id: .named("stack"), type: .stack)
            stack.layoutMotion = HostLayoutMotion(law: .eased(.milliseconds(200), curve: .linear), lanes: .all)
            var label = HostPatch(id: .named("caption"), type: .text)
            label.properties = [
                .text: .string(text), .horizontalAlignment: .enumeration(HorizontalAlignment.start.rawValue),
                .background: .color(red: 255, green: 0, blue: 0, alpha: 255),
            ]
            stack.children = .arranged([label])
            return stack
        }
        host.applyForTesting(caption("Text"))
        let native = try XCTUnwrap(host.viewForTesting(id: .named("stack")))
        let label = try XCTUnwrap(host.viewForTesting(id: .named("caption")) as? AppKitTextView)
        native.frame = NSRect(x: 0, y: 0, width: 300, height: 200)
        native.layoutSubtreeIfNeeded()
        let start = label.frame.width

        host.applyForTesting(caption("Text & typing"))
        native.layoutSubtreeIfNeeded()
        now = 100
        host.advanceAnimationsForTesting()
        native.layoutSubtreeIfNeeded()
        let (midway, wordsMidway, cutMidway) = (label.frame.width, label.textFrame.width, label.clipsToBounds)
        now = 200
        host.advanceAnimationsForTesting()
        native.layoutSubtreeIfNeeded()

        XCTAssertGreaterThan(label.frame.width, start + 1, "the caption grew")
        XCTAssertEqual(midway, (start + label.frame.width) / 2, accuracy: 1, "its box halfway")
        XCTAssertEqual(wordsMidway, label.textFrame.width, accuracy: 0.5, "its words at the width it is bound for")
        XCTAssertTrue(cutMidway, "the box cuts its words on the way")
        XCTAssertFalse(label.clipsToBounds, "and cuts nothing standing")
    }

    /// A button whose room widens around words that already fit grows its box the whole way - a button taking a
    /// wider cell, midway between the width it stood at and the one it lands at.
    @MainActor
    func testAButtonTakingAWiderRoomGrowsTheWholeWay() throws {
        var now = 0.0
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false,
            clock: { now },
            reducesMotion: { false })
        defer { host.finish() }

        func row(filling: Bool) -> HostPatch {
            var stack = HostPatch(id: .named("stack"), type: .stack)
            stack.layoutMotion = HostLayoutMotion(law: .eased(.milliseconds(200), curve: .linear), lanes: .all)
            var button = HostPatch(id: .named("details"), type: .button)
            let alignment = filling ? HorizontalAlignment.fill : HorizontalAlignment.center
            button.properties = [.text: .string("Details"), .horizontalAlignment: .enumeration(alignment.rawValue)]
            stack.children = .arranged([button])
            return stack
        }
        host.applyForTesting(row(filling: false))
        let native = try XCTUnwrap(host.viewForTesting(id: .named("stack")))
        let button = try XCTUnwrap(host.viewForTesting(id: .named("details")))
        native.frame = NSRect(x: 0, y: 0, width: 300, height: 200)
        native.layoutSubtreeIfNeeded()
        let start = button.frame.width

        host.applyForTesting(row(filling: true))
        native.layoutSubtreeIfNeeded()
        now = 100
        host.advanceAnimationsForTesting()
        native.layoutSubtreeIfNeeded()
        let midway = button.frame.width
        now = 200
        host.advanceAnimationsForTesting()
        native.layoutSubtreeIfNeeded()

        XCTAssertEqual(button.frame.width, 300, accuracy: 0.5, "it lands filling the stack")
        XCTAssertEqual(midway, (start + 300) / 2, accuracy: 1, "halfway, its box halfway: started at \(start)")
    }

    /// A button whose new words need more than its box shows them at once, laid out for the box it is bound for and
    /// standing in its middle while the box grows - cut by it - and stands them itself as it lands.
    @MainActor
    func testAButtonsGrownWordsShowAtOnceInItsGrowingBox() throws {
        var now = 0.0
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false,
            clock: { now },
            reducesMotion: { false })
        defer { host.finish() }

        func row(_ words: String) -> HostPatch {
            var stack = HostPatch(id: .named("stack"), type: .stack)
            stack.layoutMotion = HostLayoutMotion(law: .eased(.milliseconds(200), curve: .linear), lanes: .all)
            var button = HostPatch(id: .named("toggle"), type: .button)
            button.properties = [.text: .string(words), .horizontalAlignment: .enumeration(HorizontalAlignment.center.rawValue)]
            stack.children = .arranged([button])
            return stack
        }
        host.applyForTesting(row("On"))
        let native = try XCTUnwrap(host.viewForTesting(id: .named("stack")))
        let button = try XCTUnwrap(host.viewForTesting(id: .named("toggle")) as? NSButton)
        native.frame = NSRect(x: 0, y: 0, width: 300, height: 200)
        native.layoutSubtreeIfNeeded()
        let start = button.frame.width

        host.applyForTesting(row("Switched off"))
        native.layoutSubtreeIfNeeded()
        now = 100
        host.advanceAnimationsForTesting()
        native.layoutSubtreeIfNeeded()
        let (midway, saidMidway) = (button.frame.width, button.title)
        let framedMidway = (button as? AppKitButtonView)?.wordsFrame
        now = 200
        host.advanceAnimationsForTesting()
        native.layoutSubtreeIfNeeded()

        XCTAssertEqual(saidMidway, "Switched off", "midway, its new words")
        XCTAssertEqual(midway, (start + button.frame.width) / 2, accuracy: 1, "in a box halfway grown")
        XCTAssertEqual(framedMidway?.width ?? 0, button.frame.width, accuracy: 0.5, "laid out for the box it lands as")
        XCTAssertEqual(framedMidway?.midX ?? 0, midway / 2, accuracy: 0.5, "standing in the middle of the box it stands as")
        XCTAssertNil((button as? AppKitButtonView)?.wordsFrame, "landed, it stands its words itself")
        XCTAssertEqual(button.title, "Switched off")
        XCTAssertGreaterThan(button.frame.width, start + 10)
    }

    /// A button whose words come to wrap grows its box down the whole way to the lines they stand on, and shrinks
    /// the whole way back once they are cut short again.
    @MainActor
    func testAButtonWhoseWordsComeToWrapGrowsItsHeightTheWholeWay() throws {
        var now = 0.0
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false,
            clock: { now },
            reducesMotion: { false })
        defer { host.finish() }

        func row(wraps: Bool) -> HostPatch {
            var stack = HostPatch(id: .named("stack"), type: .stack)
            stack.layoutMotion = HostLayoutMotion(law: .eased(.milliseconds(200), curve: .linear), lanes: .all)
            var button = HostPatch(id: .named("long"), type: .button)
            button.properties = [
                .text: .string("Words enough to stand on more than one line"),
                .lineBreak: .enumeration((wraps ? LineBreak.wordWrap : .tailTruncation).rawValue),
                VisualElementContract.width.token: .number(180),
                .horizontalAlignment: .enumeration(HorizontalAlignment.center.rawValue),
            ]
            stack.children = .arranged([button])
            return stack
        }
        host.applyForTesting(row(wraps: false))
        let native = try XCTUnwrap(host.viewForTesting(id: .named("stack")))
        let button = try XCTUnwrap(host.viewForTesting(id: .named("long")))
        native.frame = NSRect(x: 0, y: 0, width: 300, height: 300)
        native.layoutSubtreeIfNeeded()
        var stood = button.frame.height

        for (wraps, name) in [(true, "wrapping"), (false, "cut short")] {
            host.applyForTesting(row(wraps: wraps))
            native.layoutSubtreeIfNeeded()
            let began = now
            now = began + 100
            host.advanceAnimationsForTesting()
            native.layoutSubtreeIfNeeded()
            let midway = button.frame.height
            now = began + 200
            host.advanceAnimationsForTesting()
            native.layoutSubtreeIfNeeded()
            let rests = button.frame.height

            XCTAssertGreaterThan(abs(rests - stood), 10, "\(name), its height changed")
            XCTAssertEqual(midway, (stood + rests) / 2, accuracy: 1, "\(name), halfway its box halfway: \(stood) to \(rests)")
            stood = rests
        }
    }

    /// On a page shaped as the Gallery's - a scroller of padded stacks under the application's own law - a button
    /// whose words come to wrap grows its height the whole way, and shrinks the whole way back once they are cut
    /// short again.
    @MainActor
    func testAButtonWhoseWordsComeToWrapOnAGalleryPageGrowsTheWholeWay() throws {
        var time = 0.0
        let wraps = State(wrappedValue: false)
        let host = AppKitRuntime.running(reducesMotion: false, clock: { time }) {
            Grid {
                ScrollView {
                    VStack {
                        Text("Words of the summary over the examples.")
                        VStack {
                            VStack {
                                Text("Example")
                                ZStack {
                                    VStack {
                                        VStack {
                                            Button("Words enough to stand on more than one line")
                                                .lineBreak(wraps.wrappedValue ? .wordWrap : .tailTruncation)
                                                .width(180)
                                                .alignment(horizontal: .center)
                                                .id("long")
                                        }
                                        .spacing(12)
                                    }
                                    .padding(16)
                                }
                            }
                            .spacing(8)
                        }
                        .spacing(16)
                    }
                    .spacing(24)
                    .padding(24)
                }
            }
            .width(600)
            .height(500)
        }
        defer { host.finish() }
        host.runtime.pump.turn()
        let content = try XCTUnwrap(host.windowsForTesting.first?.window?.contentView)
        let button = try XCTUnwrap(host.viewForTesting(id: .named("long")))
        func height() -> CGFloat {
            content.layoutSubtreeIfNeeded()
            return button.frame.height
        }
        var stood = height()

        for (wrap, name) in [(true, "wrapping"), (false, "cut short")] {
            wraps.wrappedValue = wrap
            host.runtime.pump.turn()
            _ = height()
            let began = time
            var heights: [CGFloat] = []
            for step in 1...60 {
                time = began + Double(step) * 16
                host.advanceAnimationsForTesting()
                heights.append(height())
            }
            let rests = heights.last ?? 0

            XCTAssertGreaterThan(abs(rests - stood), 10, "\(name), its height changed")
            XCTAssertTrue(
                heights.contains { $0 > min(stood, rests) + 1 && $0 < max(stood, rests) - 1 },
                "\(name), on its way from \(stood) to \(rests): \(heights.prefix(12))")
            stood = rests
        }
    }

    /// A text whose column widens while its words turn to the middle keeps them in their frame the whole way: their
    /// anchor travels from the start to the middle as the box grows - never jumping there on the way's first frames.
    /// Its ground is drawn, so its box cuts its words on the way; a text drawing none stands them whole.
    @MainActor
    func testAWideningTextsWordsTravelToTheMiddleInTheirFrame() throws {
        var time = 0.0
        let wide = State(wrappedValue: false)
        let host = AppKitRuntime.running(reducesMotion: false, clock: { time }) {
            Grid {
                Text("Words that move to the middle").background(.red)
                    .textAlignment(horizontal: wide.wrappedValue ? .center : .start)
                    .gridColumn(0)
                    .id("words")
            }
            .columns(.proportional(wide.wrappedValue ? 9 : 2), .proportional(1))
            .motionLaw(.eased(.milliseconds(200), curve: .linear))
            .width(600)
            .height(100)
        }
        defer { host.finish() }
        host.runtime.pump.turn()
        let content = try XCTUnwrap(host.windowsForTesting.first?.window?.contentView)
        let text = try XCTUnwrap(host.viewForTesting(id: .named("words")) as? AppKitTextView)
        content.layoutSubtreeIfNeeded()
        let start = text.frame.width

        wide.wrappedValue = true
        host.runtime.pump.turn()
        content.layoutSubtreeIfNeeded()
        var framed: [Bool] = []
        for step in 1...8 {
            time = Double(step) * 20
            host.advanceAnimationsForTesting()
            content.layoutSubtreeIfNeeded()
            framed.append(text.wordsFrame != nil)
        }
        let midway = text.frame.width
        time = 400
        host.advanceAnimationsForTesting()
        content.layoutSubtreeIfNeeded()

        XCTAssertGreaterThan(text.frame.width, start + 100, "its column widened")
        XCTAssertLessThan(midway, text.frame.width - 1, "its box on its way")
        XCTAssertEqual(framed, [Bool](repeating: true, count: 8), "its words framed every frame of the way")
        XCTAssertNil(text.wordsFrame, "landed, it stands them itself")
    }

    /// A label filling a stack whose width travels lays its words out at the width the stack is bound for: the
    /// stack lays its children out there, its own place traveling around them.
    @MainActor
    func testALabelInAStackThatTravelsKeepsItsWordsOnOneLine() throws {
        var now = 0.0
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false,
            clock: { now },
            reducesMotion: { false })
        defer { host.finish() }

        func caption(_ text: String) -> HostPatch {
            var outer = HostPatch(id: .named("outer"), type: .stack)
            outer.layoutMotion = HostLayoutMotion(law: .eased(.milliseconds(200), curve: .linear), lanes: .all)
            var stack = HostPatch(id: .named("stack"), type: .stack)
            stack.properties = [.horizontalAlignment: .enumeration(HorizontalAlignment.start.rawValue)]
            var label = HostPatch(id: .named("caption"), type: .text)
            label.properties = [.text: .string(text)]
            stack.children = .arranged([label])
            outer.children = .arranged([stack])
            return outer
        }
        host.applyForTesting(caption("The popover shows"))
        let native = try XCTUnwrap(host.viewForTesting(id: .named("outer")))
        let label = try XCTUnwrap(host.viewForTesting(id: .named("caption")))
        native.frame = NSRect(x: 0, y: 0, width: 300, height: 200)
        native.layoutSubtreeIfNeeded()
        let line = label.frame.height

        host.applyForTesting(caption("The popover is closed"))
        native.layoutSubtreeIfNeeded()
        var heights = [label.frame.height]
        for step in 1...4 {
            now = Double(step) * 50
            host.advanceAnimationsForTesting()
            native.layoutSubtreeIfNeeded()
            heights.append(label.frame.height)
        }

        XCTAssertEqual(heights.max() ?? 0, line, accuracy: 0.5, "one line all the way: \(heights)")
    }

    /// A child a patch moves starts from where it stood, travels on the
    /// layout's law, and lands exactly on its new place.
    @MainActor
    func testAChildAPatchMovesTravelsToItsNewPlace() throws {
        var now = 0.0
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false,
            clock: { now },
            reducesMotion: { false })
        defer { host.finish() }

        host.applyForTesting(stack(["a", "b"]))
        let native = try XCTUnwrap(host.viewForTesting(id: .named("stack")))
        let moved = try XCTUnwrap(host.viewForTesting(id: .named("b")))
        native.frame = NSRect(x: 0, y: 0, width: 300, height: 200)
        native.layoutSubtreeIfNeeded()
        XCTAssertEqual(moved.frame.minY, 40, accuracy: 0.001, "the first arrangement is an arrival")

        host.applyForTesting(stack(["b", "a"]))
        native.layoutSubtreeIfNeeded()
        XCTAssertEqual(moved.frame.minY, 40, accuracy: 0.001, "a child starts from where it stood")

        now = 100
        host.advanceAnimationsForTesting()
        native.layoutSubtreeIfNeeded()
        XCTAssertEqual(moved.frame.minY, 20, accuracy: 0.001, "halfway through a linear 200 ms animation")

        now = 200
        host.advanceAnimationsForTesting()
        native.layoutSubtreeIfNeeded()
        XCTAssertEqual(moved.frame.minY, 0, accuracy: 0.001, "and it lands exactly")
        XCTAssertFalse(host.animatingForTesting)
    }

    /// A room that resizes with no patch behind it holds nothing different:
    /// its children follow it exactly, because a child that glides after the
    /// user's own hand is late every frame.
    @MainActor
    func testARoomThatResizesSnapsItsChildren() throws {
        var now = 0.0
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false,
            clock: { now },
            reducesMotion: { false })
        defer { host.finish() }

        var layout = HostPatch(id: .named("layout"), type: .zStack)
        layout.layoutMotion = HostLayoutMotion(law: .eased(.milliseconds(200), curve: .linear), lanes: .all)
        var box = HostPatch(id: .named("box"), type: .rectangle)
        box.properties[VisualElementContract.width.token] = .number(50)
        box.properties[VisualElementContract.height.token] = .number(50)
        box.properties[.horizontalAlignment] = .enumeration(HorizontalAlignment.end.rawValue)
        layout.children = .arranged([box])

        host.applyForTesting(layout)
        let native = try XCTUnwrap(host.viewForTesting(id: .named("layout")))
        let moved = try XCTUnwrap(host.viewForTesting(id: .named("box")))
        native.frame = NSRect(x: 0, y: 0, width: 200, height: 100)
        native.layoutSubtreeIfNeeded()
        XCTAssertEqual(moved.frame.minX, 150, accuracy: 0.001)

        now = 50
        native.frame = NSRect(x: 0, y: 0, width: 400, height: 100)
        native.layoutSubtreeIfNeeded()

        XCTAssertEqual(moved.frame.minX, 350, accuracy: 0.001, "the child follows the room exactly")
        XCTAssertFalse(host.animatingForTesting, "a resize starts no animation")
    }

    /// A child that joins a standing layout fades in under the layout's law;
    /// the children of a first arrangement are simply there.
    @MainActor
    func testAChildThatJoinsAStandingLayoutFadesIn() throws {
        var now = 0.0
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false,
            clock: { now },
            reducesMotion: { false })
        defer { host.finish() }

        host.applyForTesting(stack(["a"]))
        let native = try XCTUnwrap(host.viewForTesting(id: .named("stack")))
        native.frame = NSRect(x: 0, y: 0, width: 300, height: 200)
        native.layoutSubtreeIfNeeded()
        let first = try XCTUnwrap(host.viewForTesting(id: .named("a")))
        XCTAssertEqual(first.alphaValue, 1, accuracy: 0.001, "a first arrangement does not fade")

        host.applyForTesting(stack(["a", "b"]))
        native.layoutSubtreeIfNeeded()
        let joined = try XCTUnwrap(host.viewForTesting(id: .named("b")))
        XCTAssertEqual(joined.alphaValue, 0, accuracy: 0.001, "it starts unseen")

        now = 100
        host.advanceAnimationsForTesting()
        XCTAssertEqual(joined.alphaValue, 0.5, accuracy: 0.001, "halfway on a linear 200 ms fade")

        now = 200
        host.advanceAnimationsForTesting()
        XCTAssertEqual(joined.alphaValue, 1, accuracy: 0.001)
        XCTAssertFalse(host.animatingForTesting)
    }

    /// A row leaving a standing stack by its exit stays drawn where it stood - a subview still, deaf to input,
    /// fading and moving as its effect says - while the row under it closes over its place at once; as the exit
    /// lands it is gone.
    @MainActor
    func testARowLeavingByItsExitIsDrawnUntilItLands() throws {
        var now = 0.0
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false,
            clock: { now },
            reducesMotion: { false })
        defer { host.finish() }
        let leaving = Transition(enter: .identity, exit: .opacity.combined(with: .translation(x: 40)))
        let law = HostLayoutMotion(law: .eased(.milliseconds(200), curve: .linear), lanes: .all)
        func rows(_ order: [String]) -> HostPatch {
            var stack = HostPatch(id: .named("stack"), type: .stack)
            stack.layoutMotion = law
            stack.children = .arranged(order.map { name in
                var box = HostPatch(id: .named(name), type: .rectangle)
                box.properties[VisualElementContract.width.token] = .number(100)
                box.properties[VisualElementContract.height.token] = .number(40)
                if name == "b" {
                    box.properties[.transition] = leaving.memberValue
                    box.layoutMotion = law
                }
                return box
            })
            return stack
        }

        host.applyForTesting(rows(["a", "b", "c"]))
        let native = try XCTUnwrap(host.viewForTesting(id: .named("stack")))
        native.frame = NSRect(x: 0, y: 0, width: 300, height: 200)
        native.layoutSubtreeIfNeeded()
        let b = try XCTUnwrap(host.viewForTesting(id: .named("b")))
        let c = try XCTUnwrap(host.viewForTesting(id: .named("c")))
        let (stood, below) = (b.frame, c.frame)

        host.applyForTesting(rows(["a", "c"]))
        native.layoutSubtreeIfNeeded()
        XCTAssertTrue(b.superview === native, "still drawn in its stack")
        XCTAssertEqual(b.frame, stood, "where it stood")
        XCTAssertEqual(native.hitTest(NSPoint(x: stood.midX, y: stood.midY)) === b, false, "and deaf to a press")
        XCTAssertEqual(native.subviews.filter { $0 === b || $0 === c }.count, 2)

        now = 100
        host.advanceAnimationsForTesting()
        native.layoutSubtreeIfNeeded()
        XCTAssertEqual(b.alphaValue, 0.5, accuracy: 0.001, "half way out")
        XCTAssertEqual(b.frame, stood, "no layout places it any more")
        XCTAssertEqual(c.frame.minY, (below.minY + stood.minY) / 2, accuracy: 0.001, "the row under it closes meanwhile")

        now = 200
        host.advanceAnimationsForTesting()
        native.layoutSubtreeIfNeeded()
        XCTAssertNil(b.superview, "gone as its exit lands")
        XCTAssertEqual(c.frame, stood, "and the row under it stands in its place")
        XCTAssertFalse(host.animatingForTesting)
    }

    /// A view entering by a move is drawn where it sets out in the very layout pass that gives it its first
    /// place - before any display frame - never one frame whole at its place first.
    @MainActor
    func testAViewEnteringByAMoveIsDrawnWhereItSetsOutFromItsFirstPass() throws {
        let host = testRuntime(
            resourceDirectory: nil, presentsWindows: false, clock: { 0 }, reducesMotion: { false })
        defer { host.finish() }
        let law = HostLayoutMotion(law: .eased(.milliseconds(200), curve: .linear), lanes: .all)
        let entering = Transition(enter: .translation(y: 40), exit: .identity)
        func rows(_ order: [String]) -> HostPatch {
            var stack = HostPatch(id: .named("stack"), type: .stack)
            stack.layoutMotion = law
            stack.children = .arranged(order.map { name in
                var box = HostPatch(id: .named(name), type: .rectangle)
                box.properties[VisualElementContract.width.token] = .number(100)
                box.properties[VisualElementContract.height.token] = .number(40)
                if name == "b" {
                    box.properties[.transition] = entering.memberValue
                    box.layoutMotion = law
                }
                return box
            })
            return stack
        }

        host.applyForTesting(rows(["a"]))
        let native = try XCTUnwrap(host.viewForTesting(id: .named("stack")))
        native.frame = NSRect(x: 0, y: 0, width: 300, height: 200)
        native.layoutSubtreeIfNeeded()

        host.applyForTesting(rows(["a", "b"]))
        native.layoutSubtreeIfNeeded()
        let b = try XCTUnwrap(host.viewForTesting(id: .named("b")))
        XCTAssertEqual(try XCTUnwrap(b.layer).transform.m42, 40, accuracy: 0.001, "where it sets out, at once")
    }

    /// A thumbnail coming back from its picture - made in a row the same patch makes, under an application that
    /// moves - is set out over the picture's rectangle from the layout pass that places it, the row unfaded; the
    /// picture, kept by its ZStack, stands drawn whole where it was and in front of the row, the larger of the two -
    /// it alone crosses over, late - and the thumbnail stands whole under it.
    @MainActor
    func testAThumbnailComingBackSetsOutUnderItsPictureFromItsFirstPass() throws {
        let host = testRuntime(
            resourceDirectory: nil, presentsWindows: false, clock: { 0 }, reducesMotion: { false })
        defer { host.finish() }
        host.runtime.travelingLayouts.applicationLaw = .eased(.milliseconds(200), curve: .linear)
        let law = HostLayoutMotion(law: .eased(.milliseconds(700), curve: .linear), lanes: .all)
        func keyed(_ id: String, _ key: Int, width: Double?, height: Double) -> HostPatch {
            var box = HostPatch(id: .named(id), type: .rectangle)
            box.properties[.transitionID] = .number(Double(key))
            if let width { box.properties[VisualElementContract.width.token] = .number(width) }
            box.properties[VisualElementContract.height.token] = .number(height)
            box.layoutMotion = law
            return box
        }
        func scope(_ children: [HostPatch]) -> HostPatch {
            var scope = HostPatch(id: .named("scope"), type: .zStack)
            scope.children = .arranged(children)
            return scope
        }
        var row = HostPatch(id: .named("row"), type: .stack)
        row.properties[StackContract.orientation.token] = Orientation.horizontal.memberValue
        row.properties[.horizontalAlignment] = .enumeration(HorizontalAlignment.start.rawValue)
        row.properties[.verticalAlignment] = .enumeration(VerticalAlignment.top.rawValue)
        row.children = .arranged((0..<3).map { keyed("thumbnail\($0)", $0, width: 56, height: 40) })

        host.applyForTesting(scope([keyed("picture", 1, width: nil, height: 150)]))
        let native = try XCTUnwrap(host.viewForTesting(id: .named("scope")))
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 300, height: 150), styleMask: .borderless, backing: .buffered,
            defer: false)
        window.contentView?.addSubview(native)
        native.frame = NSRect(x: 0, y: 0, width: 300, height: 150)
        native.layoutSubtreeIfNeeded()
        // Frames pass before the picture is pressed: the scope is no layout its patch made any more.
        for _ in 0..<3 { host.runtime.displayCycle.frame(now: 0) }

        host.applyForTesting(scope([row]))
        native.layoutSubtreeIfNeeded()
        let thumbnail = try XCTUnwrap(host.viewForTesting(id: .named("thumbnail1")))
        let layer = try XCTUnwrap(thumbnail.layer)
        XCTAssertEqual(layer.transform.m11, 300.0 / 56, accuracy: 0.01, "as wide as the picture, at once")
        XCTAssertEqual(layer.transform.m22, 150.0 / 40, accuracy: 0.01, "as tall as the picture, at once")
        var shown: NSView? = thumbnail.superview
        while let view = shown, view !== native {
            XCTAssertFalse(view.isHidden, "\(view) hidden")
            XCTAssertEqual(view.alphaValue, 1, accuracy: 0.001, "\(view) faded")
            shown = view.superview
        }
        XCTAssertEqual(thumbnail.alphaValue, 1, accuracy: 0.001, "behind the picture, whole")
        let kept = host.runtime.tree.root?.retainedExits.first { $0.id == .named("picture") }
        let picture = try XCTUnwrap((kept?.native as? AppKitElement)?.view)
        XCTAssertTrue(picture.superview === native, "the picture kept as it goes along")
        XCTAssertEqual(picture.alphaValue, 1, accuracy: 0.001, "drawn whole as it sets out")
        let thumbnails = try XCTUnwrap(host.viewForTesting(id: .named("row")))
        let drawn = native.subviews.filter { $0 === thumbnails || $0 === picture }
        XCTAssertEqual(drawn, [thumbnails, picture], "the picture in front")
    }

    /// A CARD COMING BACK FROM ITS DETAIL INTO THE DECK A CUSTOM LAYOUT PLACES SETS OUT FROM THE DETAIL: the deck's
    /// first pass asks its program, so the card is first placed in its holder - sixty by eighty - never across the
    /// deck's room, and is drawn as large as the detail as it sets out.
    @MainActor
    func testACardComingBackIntoItsDeckSetsOutFromItsDetail() throws {
        let opened = State(wrappedValue: true)
        let way = MotionLaw.eased(.milliseconds(600), curve: .linear)
        let host = AppKitRuntime.running {
            VStack {
                if opened.wrappedValue {
                    Rectangle().id(5).transitionID(5).height(200).motionLaw(way)
                } else {
                    Layout([5, 6], parameters: State(wrappedValue: 0.0).projectedValue) { card in
                        Rectangle().id(card).transitionID(card).motionLaw(way)
                    } placements: { _, _ in
                        [Placement(Rect(x: 40, y: 40, width: 60, height: 80)),
                         Placement(Rect(x: 110, y: 40, width: 60, height: 80), transform: .scale(0.8))]
                    }
                    .height(200)
                }
            }
        }
        defer { host.finish() }
        let content = try XCTUnwrap(host.windowsForTesting.first?.window?.contentView)
        content.layoutSubtreeIfNeeded()
        for _ in 0..<3 { host.runtime.displayCycle.frame(now: 0) }
        let detail = try XCTUnwrap(host.runtime.tree.root?.first(type: .rectangle))
        let width = try XCTUnwrap((detail.native as? AppKitElement)?.view).frame.width

        opened.wrappedValue = false
        host.runtime.pump.turn()
        content.layoutSubtreeIfNeeded()
        let deck = try XCTUnwrap(host.runtime.tree.root?.first(type: .layout))
        let card = try XCTUnwrap(deck.children.first?.children.first)
        let view = try XCTUnwrap((card.native as? AppKitElement)?.view)
        XCTAssertEqual(view.frame.size, NSSize(width: 60, height: 80), "first placed in its holder")
        let layer = try XCTUnwrap(view.layer)
        XCTAssertEqual(layer.transform.m22, 200.0 / 80, accuracy: 0.01, "as tall as the detail as it sets out")
        XCTAssertEqual(layer.transform.m11, width / 60, accuracy: 0.01, "as wide as the detail as it sets out")
    }

    /// A view leaving out of its room, in a stack narrower than the scroller showing it, goes wholly past the
    /// scroller's edge - the stack draws beyond its own room - as AppKit lays both out.
    @MainActor
    func testAViewLeavingOutOfItsRoomGoesPastTheScrollerShowingIt() throws {
        let host = testRuntime(
            resourceDirectory: nil, presentsWindows: false, clock: { 0 }, reducesMotion: { false })
        defer { host.finish() }
        let law = HostLayoutMotion(law: .eased(.milliseconds(200), curve: .linear), lanes: .all)
        func scroller(_ notes: [String]) -> HostPatch {
            var stack = HostPatch(id: .named("stack"), type: .stack)
            stack.properties[VisualElementContract.width.token] = .number(200)
            stack.layoutMotion = law
            stack.children = .arranged(notes.map { name in
                var note = HostPatch(id: .named(name), type: .rectangle)
                note.properties[VisualElementContract.width.token] = .number(100)
                note.properties[VisualElementContract.height.token] = .number(40)
                note.properties[.transition] = Transition(enter: .identity, exit: .outside(.right)).memberValue
                note.layoutMotion = law
                return note
            })
            var scroll = HostPatch(id: .named("scroll"), type: .scrollView)
            scroll.children = .arranged([stack])
            return scroll
        }

        host.applyForTesting(scroller(["note"]))
        let native = try XCTUnwrap(host.viewForTesting(id: .named("scroll")))
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 300, height: 200), styleMask: .borderless, backing: .buffered,
            defer: false)
        window.contentView?.addSubview(native)
        native.frame = NSRect(x: 0, y: 0, width: 300, height: 200)
        native.layoutSubtreeIfNeeded()
        let view = try XCTUnwrap(host.viewForTesting(id: .named("note")))
        let across = view.convert(view.bounds, to: native).minX
        let stack = try XCTUnwrap(host.viewForTesting(id: .named("stack")))
        XCTAssertLessThan(stack.frame.width, 300, "the stack is narrower than its scroller")
        let note = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("note")))

        host.applyForTesting(scroller([]))
        XCTAssertEqual(note.lifecycle, .exiting)
        XCTAssertEqual(note.exitEnds[.translationX] ?? .nan, 300 - across, accuracy: 0.5, "past the scroller's edge")
    }

    /// Where the user asks for less movement, every child arrives and none
    /// fades in.
    @MainActor
    func testUnderReducedMotionEveryChildArrives() throws {
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false,
            clock: { 0 },
            reducesMotion: { true })
        defer { host.finish() }

        host.applyForTesting(stack(["a", "b"]))
        let native = try XCTUnwrap(host.viewForTesting(id: .named("stack")))
        let moved = try XCTUnwrap(host.viewForTesting(id: .named("b")))
        native.frame = NSRect(x: 0, y: 0, width: 300, height: 200)
        native.layoutSubtreeIfNeeded()

        host.applyForTesting(stack(["b", "a", "c"]))
        native.layoutSubtreeIfNeeded()
        let joined = try XCTUnwrap(host.viewForTesting(id: .named("c")))

        XCTAssertEqual(moved.frame.minY, 0, accuracy: 0.001)
        XCTAssertEqual(joined.alphaValue, 1, accuracy: 0.001)
        XCTAssertFalse(host.animatingForTesting)
    }
}
#endif
