// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIGTK
@testable import StateUIGTKDriver
import CStateUIGTK
import StateUIConformance
import XCTest

/// A caption whose words a button lengthens, in a stack 300 wide traveling on a 200 ms linear law.
private struct LengtheningPage: View {
    var padding = 0.0
    @State private var long = false

    var body: some View {
        VStack {
            Text(long ? "Text & typing" : "Text").alignment(horizontal: .start).padding(Insets(padding)).background(.red)
            Button("Longer") { long = true }
        }
        .motionLaw(.eased(.milliseconds(200), curve: .linear))
        .width(300)
        .alignment(horizontal: .start, vertical: .top)
    }
}

/// A button whose words a state lengthens, in the middle of a stack whose children travel for 200 ms.
private struct SwitchedPage: View {
    let on: State<Bool>

    var body: some View {
        VStack {
            Button(on.wrappedValue ? "On" : "Switched off").alignment(horizontal: .center)
        }
        .motionLaw(.eased(.milliseconds(200), curve: .linear))
        .width(300)
        .alignment(vertical: .top)
    }
}

/// A button 180 wide whose long words wrap as a state says, in a stack whose children travel for 200 ms.
private struct WrappingPage: View {
    let wraps: State<Bool>

    var body: some View {
        VStack {
            Button("Words enough to stand on more than one line") {}
                .lineBreak(wraps.wrappedValue ? .wordWrap : .tailTruncation)
                .width(180)
                .alignment(horizontal: .center)
        }
        .motionLaw(.eased(.milliseconds(200), curve: .linear))
        .width(300)
        .alignment(vertical: .top)
    }
}

/// A button in one of `form`s - its picture beside its words, a split, a menu - whose words lengthen as a state
/// says, in a stack 300 wide traveling on a 200 ms linear law.
private struct LengtheningButtonPage: View {
    let form: String
    let long: State<Bool>

    var body: some View {
        VStack {
            switch form {
            case "picture":
                Button {} label: { Label(long.wrappedValue ? "Information" : "Info", icon: .info) }.alignment(horizontal: .center)
            case "split":
                Button(long.wrappedValue ? "Export the file" : "Export") {}.menu { Button("As PDF") {} }
                    .alignment(horizontal: .center)
            default:
                Menu(long.wrappedValue ? "Share the file" : "Share") { Button("Mail") {} }.alignment(horizontal: .center)
            }
        }
        .motionLaw(.eased(.milliseconds(200), curve: .linear))
        .width(300)
        .alignment(vertical: .top)
    }
}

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
@MainActor
final class GTKLayoutMotionTests: XCTestCase {
    /// A button's words beside its picture take no frame: its box grows its own size the whole way, cutting the words
    /// that follow it, and lands exactly.
    func testAPicturedButtonsBoxGrowsTheWholeWay() throws {
        try onUIThread {
            let clock = DriverClock()
            let long = State(wrappedValue: false)
            let host = GTKRuntime.running(clock: clock) { LengtheningButtonPage(form: "picture", long: long) }
            host.layOut()
            let button = try XCTUnwrap(host.views(GTKButtonView.self).first)
            let start = button.laidOutFrame.width
            let resting = gtk_widget_get_overflow(button.widget)

            long.wrappedValue = true
            host.runtime.pump.turn()
            host.layOut()
            clock.now += 100
            host.frame()
            host.layOut()
            let midway = button.laidOutFrame.width
            let cut = gtk_widget_get_overflow(button.widget) == GTK_OVERFLOW_HIDDEN
            clock.now += 200
            host.frame()
            host.layOut()
            let end = button.laidOutFrame.width

            XCTAssertGreaterThan(end, start + 10, "the button grew")
            XCTAssertEqual(midway, (start + end) / 2, accuracy: 1.5, "its box halfway: \(start) to \(end)")
            XCTAssertTrue(cut, "the box cuts its words on the way")
            XCTAssertEqual(gtk_widget_get_overflow(button.widget), resting, "landed, it cuts as it did")
        }
    }

    /// A split button's and a menu's lengthening words stand at the width they rest at on the way, in the middle of
    /// the part holding them beside the arrow.
    func testAMenusGrownWordsStandAsTheyRestOnTheWay() throws {
        for form in ["split", "menu"] {
            try onUIThread {
                let clock = DriverClock()
                let long = State(wrappedValue: false)
                let host = GTKRuntime.running(clock: clock) { LengtheningButtonPage(form: form, long: long) }
                host.layOut()
                let button = try XCTUnwrap(host.views(GTKButtonView.self).first)
                @MainActor func words() throws -> (width: Double, fromMiddle: Double) {
                    let label = GTKWidget(try XCTUnwrap(button.captionLabel))
                    let part = try XCTUnwrap(gtk_widget_get_parent(gtk_widget_get_parent(label)))
                    var (words, holder) = (graphene_rect_t(), graphene_rect_t())
                    _ = gtk_widget_compute_bounds(label, button.widget, &words)
                    _ = gtk_widget_compute_bounds(part, button.widget, &holder)
                    let middle = Double(words.origin.x + words.size.width / 2 - holder.origin.x - holder.size.width / 2)
                    return (Double(words.size.width), middle)
                }

                long.wrappedValue = true
                host.runtime.pump.turn()
                host.layOut()
                clock.now += 100
                host.frame()
                host.layOut()
                let midway = try words()
                clock.now += 200
                host.frame()
                host.layOut()
                let rests = try words()

                XCTAssertEqual(midway.width, rests.width, accuracy: 1, "\(form): its words at the width they rest at")
                XCTAssertEqual(midway.fromMiddle, rests.fromMiddle, accuracy: 1, "\(form): in the middle of their part")
            }
        }
    }

    /// A wrapping text turning to the middle while its grid column widens stands its words, on the way, on the lines
    /// they take at its box's width - measured out of their frame, never at the frame's last width.
    /// Its ground is drawn, so its box cuts its words on the way; a text drawing none stands them whole.
    func testATurningTextsWordsTakeTheLinesOfEachNewBox() throws {
        try onUIThread {
            let clock = DriverClock()
            let wide = State(wrappedValue: false)
            let host = GTKRuntime.running(clock: clock) {
                Grid {
                    Text("Words enough to break onto more than one line in a narrow column of a grid").background(.red)
                        .textAlignment(horizontal: wide.wrappedValue ? .center : .start)
                        .gridColumn(0)
                        .id("words")
                }
                .columns(.proportional(wide.wrappedValue ? 9 : 1), .proportional(1))
                .motionLaw(.eased(.milliseconds(200), curve: .linear))
                .width(600)
                .height(200)
            }
            host.layOut()
            let text = try XCTUnwrap(host.view(id: .named("words")) as? GTKTextualView)
            let start = text.laidOutFrame.width

            wide.wrappedValue = true
            host.runtime.pump.turn()
            host.layOut()
            clock.now += 100
            host.frame()
            host.layOut()
            let frame = try XCTUnwrap(text.wordsFrame, "framed on its way")
            let box = text.laidOutFrame.width
            let lines = GTKMeasured.of(text.presentedControl, across: false, forSize: Int32(box.rounded(.down))).natural

            XCTAssertGreaterThan(box, start + 50, "its column on its way: \(start) to \(box)")
            XCTAssertEqual(frame.height, Double(lines), accuracy: 1, "on the lines its box gives them")
        }
    }

    /// Words standing in their frame while their box travels ask GTK no baseline past the least they ask, and are as
    /// tall as they stand in the frame whatever width they are measured for - measured below their own least width,
    /// GTK warns, every frame of the way.
    func testFramedWordsMeasureAsTheyStandInTheirFrame() throws {
        try onUIThread {
            let clock = DriverClock()
            let wraps = State(wrappedValue: false)
            let host = GTKRuntime.running(clock: clock) { WrappingPage(wraps: wraps) }
            host.layOut()
            let button = try XCTUnwrap(host.views(GTKButtonView.self).first)

            wraps.wrappedValue = true
            host.runtime.pump.turn()
            host.layOut()
            clock.now += 100
            host.frame()
            let frame = try XCTUnwrap(button.wordsFrame, "its words stand in their frame")
            // Asked of the caption itself: GTK takes back a baseline past the size as it warns of it.
            let caption = try XCTUnwrap(button.caption)
            let narrow = try XCTUnwrap(caption.measured(across: false, forSize: 40))
            let framed = try XCTUnwrap(caption.measured(across: false, forSize: Int32(frame.width)))

            XCTAssertLessThanOrEqual(narrow.leastBaseline, narrow.least, "no baseline past the least it asks")
            XCTAssertEqual(narrow.natural, framed.natural, "as tall as they stand in the frame")
        }
    }

    /// A label whose words lengthen has them laid out once, at the width its box is bound for, standing in the box as
    /// it travels - the box growing its own width and cutting them on the way - and stands them itself once it lands.
    /// Its ground is drawn, so its box cuts its words on the way; a text drawing none stands them whole.
    func testATextsWordsStandAtTheWidthItTravelsTo() throws {
        try onUIThread {
            let clock = DriverClock()
            let host = GTKRuntime.running(clock: clock) { LengtheningPage() }
            let text = try XCTUnwrap(host.views(GTKTextView.self).first)
            let start = Double(gtk_widget_get_width(text.widget))

            try XCTUnwrap(host.views(GTKButtonView.self).first).click()
            host.runtime.pump.turn()
            host.layOut()
            clock.now += 100
            host.frame()
            let midway = Double(gtk_widget_get_width(text.widget))
            let wordsMidway = Double(gtk_widget_get_width(Self.words(of: text)))
            let cutMidway = gtk_widget_get_overflow(text.widget) == GTK_OVERFLOW_HIDDEN
            clock.now += 200
            host.frame()
            let rests = Double(gtk_widget_get_width(text.widget))

            XCTAssertGreaterThan(rests, start + 1, "the caption grew")
            XCTAssertEqual(midway, (start + rests) / 2, accuracy: 1.5, "its box halfway: \(start) to \(rests)")
            XCTAssertEqual(wordsMidway, rests, accuracy: 1, "its words at the width it is bound for")
            XCTAssertTrue(cutMidway, "the box cuts its words on the way")
            XCTAssertNotEqual(gtk_widget_get_overflow(text.widget), GTK_OVERFLOW_HIDDEN, "and cuts nothing standing")
        }
    }

    /// A text with padding whose words lengthen stands them inside its padding while framed on the way, as it stands
    /// them at rest - the frame given in its box, its words in its content.
    /// Its ground is drawn, so its box cuts its words on the way; a text drawing none stands them whole.
    func testATextsFramedWordsStandInsideItsPadding() throws {
        try onUIThread {
            let clock = DriverClock()
            let host = GTKRuntime.running(clock: clock) { LengtheningPage(padding: 12) }
            let text = try XCTUnwrap(host.views(GTKTextView.self).first)
            @MainActor func inset() -> Double {
                var words = graphene_rect_t()
                _ = gtk_widget_compute_bounds(text.label, text.widget, &words)
                return Double(words.origin.x) - GTKView.borderBox(of: text.widget).x
            }
            let standing = inset()

            try XCTUnwrap(host.views(GTKButtonView.self).first).click()
            host.runtime.pump.turn()
            host.layOut()
            clock.now += 100
            host.frame()
            let (framed, insetMidway) = (text.wordsFrame, inset())

            XCTAssertEqual(standing, 12, accuracy: 0.5, "standing, its words inside its padding")
            XCTAssertNotNil(framed, "framed on the way")
            XCTAssertEqual(insetMidway, 12, accuracy: 0.5, "framed, its words inside its padding still")
        }
    }

    /// The widget a text lays its words out in: its label.
    private static func words(of text: GTKTextView) -> GTKWidget {
        if GTKTestHost.holds(text.widget, gtk_label_get_type()) { return text.widget }
        var child = gtk_widget_get_first_child(text.widget)
        while let each = child, !GTKTestHost.holds(each, gtk_label_get_type()) { child = gtk_widget_get_next_sibling(each) }
        return child ?? text.widget
    }

    /// A button whose new words need more than its box shows them at once, laid out for the box it is bound for and
    /// standing in its middle while the box grows - cut by it - and stands them itself as it lands.
    func testAButtonsGrownWordsShowAtOnceInItsGrowingBox() throws {
        try onUIThread {
            let clock = DriverClock()
            let on = State(wrappedValue: true)
            let host = GTKRuntime.running(clock: clock) { SwitchedPage(on: on) }
            host.layOut()
            let button = try XCTUnwrap(host.views(GTKButtonView.self).first)
            @MainActor func said() -> String {
                button.captionLabel.map { String(cString: gtk_label_get_text($0)) } ?? ""
            }
            let start = button.laidOutFrame.width

            on.wrappedValue = false
            host.runtime.pump.turn()
            host.layOut()
            clock.now += 100
            host.frame()
            let midway = button.laidOutFrame.width
            let (saidMidway, framedMidway) = (said(), button.wordsFrame)
            clock.now += 100
            host.frame()
            let end = button.laidOutFrame.width

            XCTAssertEqual(saidMidway, "Switched off", "midway, its new words")
            XCTAssertEqual(midway, (start + end) / 2, accuracy: 1.5, "in a box halfway grown")
            XCTAssertEqual(framedMidway?.width ?? 0, end, accuracy: 1, "laid out for the box it lands as")
            XCTAssertEqual(
                (framedMidway?.x ?? 0) + (framedMidway?.width ?? 0) / 2, midway / 2, accuracy: 1,
                "standing in the middle of the box it stands as")
            XCTAssertNil(button.wordsFrame, "landed, it stands its words itself")
            XCTAssertEqual(said(), "Switched off")
            XCTAssertGreaterThan(end, start + 10)
        }
    }

    /// A button whose words come to wrap grows its box down the whole way to the lines they stand on, and shrinks
    /// the whole way back once they are cut short again - the Button sample's "Wrap the long words".
    func testAButtonWhoseWordsComeToWrapGrowsItsHeightTheWholeWay() throws {
        try onUIThread {
            let clock = DriverClock()
            let wraps = State(wrappedValue: false)
            let host = GTKRuntime.running(clock: clock) { WrappingPage(wraps: wraps) }
            host.layOut()
            let button = try XCTUnwrap(host.views(GTKButtonView.self).first)
            var stood = Double(gtk_widget_get_height(button.widget))

            for (wrap, name) in [(true, "wrapping"), (false, "cut short")] {
                wraps.wrappedValue = wrap
                host.runtime.pump.turn()
                host.layOut()
                clock.now += 100
                host.frame()
                let midway = Double(gtk_widget_get_height(button.widget))
                clock.now += 100
                host.frame()
                let rests = Double(gtk_widget_get_height(button.widget))

                XCTAssertGreaterThan(abs(rests - stood), 10, "\(name), its height changed")
                XCTAssertEqual(
                    midway, (stood + rests) / 2, accuracy: 1.5, "\(name), halfway its box halfway: \(stood) to \(rests)")
                stood = rests
            }
        }
    }

    /// A label filling a stack whose width travels lays its words out at the width the stack is bound for: the
    /// stack lays its children out there, its own place traveling around them - the words never break onto a second
    /// line on the way, as the Popover sample's did as its popover closed.
    func testALabelInAStackThatTravelsKeepsItsWordsOnOneLine() throws {
        try onUIThread {
            let clock = DriverClock()
            let open = State(wrappedValue: true)
            let host = GTKRuntime.running(clock: clock) { SaidPage(open: open) }
            host.layOut()
            let said = try XCTUnwrap(host.view(id: .named("said")))
            let stack = try XCTUnwrap(host.view(id: .named("stack")))
            let line = gtk_widget_get_height(said.widget)

            open.wrappedValue = false
            host.runtime.pump.turn()
            host.layOut()
            var (heights, widths) = ([gtk_widget_get_height(said.widget)], [gtk_widget_get_width(stack.widget)])
            for now in stride(from: 50, through: 800, by: 50) {
                clock.now = Double(now)
                host.frame()
                heights.append(gtk_widget_get_height(said.widget))
                widths.append(gtk_widget_get_width(stack.widget))
            }

            XCTAssertTrue(widths.contains { $0 > widths[0] + 1 && $0 < widths[widths.count - 1] - 1 }, "\(widths)")
            XCTAssertEqual(heights.max() ?? 0, line, "one line all the way: \(heights)")
        }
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

    func testAChildAPatchMovesTravelsToItsNewPlace() throws {
        try onUIThread {
            let clock = DriverClock()
            let host = GTKRuntime.bare(clock: clock)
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
            let host = GTKRuntime.bare(clock: clock)
            host.apply(Self.stack(["a"]))
            host.layOut()

            host.apply(Self.stack(["a", "b"]))
            host.layOut()
            let joined = try XCTUnwrap(host.view(id: .named("b")))
            XCTAssertEqual(joined.drawnOpacity, 0, accuracy: GTKView.opacityStep)

            clock.now = 100
            host.frame()
            XCTAssertEqual(joined.drawnOpacity, 0.5, accuracy: GTKView.opacityStep)

            clock.now = 200
            host.frame()
            XCTAssertEqual(joined.drawnOpacity, 1, accuracy: GTKView.opacityStep)
        }
    }

    /// A row leaving a standing stack by its exit stays drawn where it stood - held by its stack still, allocated
    /// each pass, fading as its effect says - while the row below it closes over its place; as the exit lands the
    /// stack holds it no more.
    func testARowLeavingByItsExitIsDrawnUntilItLands() throws {
        try onUIThread {
            let clock = DriverClock()
            let host = GTKRuntime.bare(clock: clock)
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
            let layout = try XCTUnwrap(host.view(id: .named("stack")) as? GTKLayoutView)
            let gone = try XCTUnwrap(host.view(id: .named("b")))
            let below = try XCTUnwrap(host.view(id: .named("c")))
            XCTAssertEqual(below.frame.y, 80)

            host.apply(rows(["a", "c"]))
            host.layOut()
            XCTAssertTrue(layout.leaving.contains { $0 === gone }, "still held by its stack")
            XCTAssertEqual(gone.frame.y, 40, "where it stood")

            clock.now = 100
            host.frame()
            host.layOut()
            XCTAssertEqual(gone.drawnOpacity, 0.5, accuracy: GTKView.opacityStep, "half way out")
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
            let host = GTKRuntime.bare(clock: DriverClock(), reducesMotion: true)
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
            let host = GTKRuntime.bare(clock: clock)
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
            XCTAssertEqual(first.drawnOpacity, 0.5, accuracy: GTKView.opacityStep)
            XCTAssertEqual(second.frame.y, 40)

            clock.now = 100
            host.frame()
            XCTAssertFalse(first.isShown, "gone when the fade landed")
            XCTAssertEqual(first.drawnOpacity, 1, accuracy: GTKView.opacityStep, "at the opacity the tree describes")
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
            let host = GTKRuntime.bare(clock: clock)
            host.apply(Self.stack(["first", "second"]))
            let first = try XCTUnwrap(host.view(id: .named("first")))
            host.layOut()

            host.apply(Self.stack(["first", "second"], hidden: ["first"]))
            clock.now = 50
            host.frame()
            host.apply(Self.stack(["first", "second"]))
            XCTAssertEqual(first.drawnOpacity, 0.5, accuracy: GTKView.opacityStep, "up again from where the fade reached")

            clock.now = 150
            host.frame()
            XCTAssertEqual(first.drawnOpacity, 1, accuracy: GTKView.opacityStep)
            XCTAssertTrue(first.isShown, "and never gone")
        }
    }
}
