// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIWinUI
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWinUI
@testable import StateUIWinUIDriver
import StateUIConformance
import XCTest

final class WinUIPagesTests: XCTestCase {
    func testAPopoverHasItsSolidThemeBackgroundBeforeOpening() throws {
        try onUIThread {
            let content = WinUIPopoverView()
            let flyout = try XCTUnwrap(stateui_winui_popover_make(content.number, content.handle))
            defer { stateui_winui_release(flyout) }
            let fill = Self.words(flyout, "popoverBackground")
            XCTAssertTrue(fill.hasPrefix("#FF"), fill)
            XCTAssertFalse(stateui_winui_popover_is_open(flyout))
        }
    }

    /// What an item shows is the bar's: one showing its words alone stands with no picture on the bar, and behind
    /// "more" - an entry of its menu - with its picture, as every entry there.
    func testAnItemsWordsAloneAreTheBarsNotItsMores() throws {
        try onUIThread {
            let host = WinUIRuntime.running {
                Text("Actions").pageTitle("Actions").toolbar {
                    Button {} label: { Label("Save", icon: "test_dot.png") }.shows(.textOnly)
                    Button {} label: { Label("Share", icon: "test_dot.png") }.shows(.textOnly).placement(at: .overflow)
                }
            }
            let titleBar = try XCTUnwrap(host.window?.titleBar)
            let icons = (0..<2).map { place in
                WinUIStrings.read { stateui_winui_read(titleBar.handle, "action \(place) icon", $0, $1) }
            }

            XCTAssertEqual(icons[0], "", "on the bar, its words alone")
            XCTAssertNotEqual(icons[1], "", "behind more, an entry with its picture")
        }
    }

    /// A bar's edge shows only where a window told a bar stands: a list's row, a popover, an overlay and a page no
    /// window told of a bar draw no line.
    func testABarsEdgeShowsOnlyWhereABarStands() {
        onUIThread {
            let containers: [WinUISingleChildView] = [
                WinUIItemCell(), WinUIPopoverView(), WinUISingleChildView(), WinUIPageView(),
            ]
            for container in containers {
                container.layout(Rect(x: 0, y: 0, width: 300, height: 40))
                let lines = container.heldViews().filter { $0 is WinUISeparatorView && $0.isShown }
                XCTAssertEqual(lines.count, 0, "\(type(of: container)) draws a bar's edge with no bar over it")
            }
        }
    }

    /// A detail page beside the open sidebar is laid out in the room beside it, however the sidebar opened: a
    /// scroller's content there is as wide as the scroller.
    func testADetailBesideTheSidebarTakesTheRoomBesideIt() throws {
        try onUIThread {
            let open = State(wrappedValue: false)
            let host = WinUIRuntime.running(room: WinUITestHost.wideRoom) {
                SidebarView {
                    TitledPage(title: "Menu")
                } detail: {
                    ScrollView {
                        VStack { HStack { Text("row") } }
                    }
                }
                .showsSidebar(open.projectedValue)
            }
            let window = try XCTUnwrap(host.window)
            host.settle { open.wrappedValue }
            window.titleBar.chose(-2)
            host.runtime.pump.turn()
            window.titleBar.chose(-2)
            host.runtime.pump.turn()
            host.layOut()

            let scroller = try XCTUnwrap(host.views(WinUIScrollView.self).first)
            let row = try XCTUnwrap(host.views(WinUIStackView.self).last)
            XCTAssertTrue(open.wrappedValue)
            XCTAssertGreaterThan(scroller.frame.width, 0)
            XCTAssertEqual(row.frame.width, scroller.frame.width, "the row across the scroller's content")
        }
    }

    /// As the sidebar beside the detail slides out and in, the detail's box takes every width between, frame by frame,
    /// not its end width at once - what stands in it laid out at that end width.
    func testTheDetailTakesTheWidthsBetweenAsTheSidebarSlides() throws {
        try onUIThread {
            let open = State(wrappedValue: true)
            let host = WinUIRuntime.running(room: WinUITestHost.wideRoom) {
                SidebarView {
                    Text("Menu words").pageTitle("Menu")
                } detail: {
                    ScrollView { VStack { HStack { Text("row") } } }
                }
                .showsSidebar(open.projectedValue)
            }
            let scroller = try XCTUnwrap(host.views(WinUIScrollView.self).first)
            let detail = try XCTUnwrap(host.views(WinUIPageView.self).first { $0.items.first?.view === scroller })
            host.settle { detail.laidOutFrame.width > 0 }
            let beside = detail.laidOutFrame.width

            for (shown, name) in [(false, "out"), (true, "in")] {
                open.wrappedValue = shown
                var widths: [Double] = []
                for _ in 0..<60 {
                    host.step()
                    let width = detail.laidOutFrame.width
                    if widths.last != width { widths.append(width) }
                }
                let (from, to) = shown ? (widths.max() ?? 0, beside) : (beside, widths.max() ?? 0)
                XCTAssertTrue(
                    widths.contains { $0 > min(from, to) + 1 && $0 < max(from, to) - 1 },
                    "sliding \(name), the detail stood at \(widths)")
                XCTAssertEqual(widths.last ?? 0, shown ? beside : to, accuracy: 0.5, "and rests at its end width")
            }
        }
    }

    /// As the sidebar beside the detail slides out and in, every box follows the slide live - a text's growing from the
    /// box it stood in to the one it rests in - and the text's words stand laid out in the box they rest in from the
    /// slide's start, never at the widths between, where they would break onto other lines.
    func testTheDetailsWordsStandWhereTheSlideRests() throws {
        try onUIThread {
            let open = State(wrappedValue: true)
            let host = WinUIRuntime.running(room: WinUITestHost.wideRoom) {
                SidebarView {
                    Text("Menu words").pageTitle("Menu")
                } detail: {
                    VStack { Text(String(repeating: "Words that wrap across the detail. ", count: 12)) }
                }
                .showsSidebar(open.projectedValue)
            }
            let text = try XCTUnwrap(host.views(WinUITextView.self).first { $0.text.hasPrefix("Words") })
            host.settle { text.laidOutFrame.width > 0 }
            var stood = text.laidOutFrame.width

            for (shown, name) in [(false, "out"), (true, "in")] {
                let stoodWords = text.laidOutWords.width
                open.wrappedValue = shown
                var (boxes, words): ([Double], [Double]) = ([], [])
                for _ in 0..<60 {
                    host.step()
                    let (box, laid) = (text.laidOutFrame.width, text.laidOutWords.width)
                    if boxes.last != box { boxes.append(box) }
                    if words.last != laid { words.append(laid) }
                }
                let (rests, restWords) = (boxes.last ?? 0, text.laidOutWords.width)
                let between = { (width: Double) in width > min(stood, rests) + 1 && width < max(stood, rests) - 1 }
                XCTAssertGreaterThan(abs(rests - stood), 100, "sliding \(name), the detail's room changed")
                XCTAssertTrue(boxes.contains(where: between), "sliding \(name), its box on the way: \(boxes)")
                XCTAssertTrue(
                    words.allSatisfy { abs($0 - stoodWords) < 0.5 || abs($0 - restWords) < 0.5 },
                    "sliding \(name), its words as they stood or as they rest, never between: \(words)")
                stood = rests
            }
        }
    }

    /// While the sidebar beside the detail slides, the detail's words stay drawn every frame - their box cuts them,
    /// never hides them - and once it rests they stand in their box alone, on a page shaped as the Gallery's sample:
    /// a scroller of an example and its notes, pushed on a stack over another, in its window's room.
    func testTheDetailsWordsStayDrawnWhileTheSlideMovesAndAfter() throws {
        try onUIThread {
            let clock = DriverClock()
            let open = State(wrappedValue: true)
            let host = Self.samplePageBesideASidebar(open: open, clock: clock)
            let split = try XCTUnwrap(host.views(WinUISidebarView.self).first)
            let notes = (1...4).compactMap { host.view(id: .named("note\($0)")) as? WinUITextView }
            XCTAssertEqual(notes.count, 4)
            host.layOut()
            host.settle { notes.allSatisfy { $0.laidOutFrame.width > 0 } }
            for text in notes {
                XCTAssertGreaterThan(Self.ink(text), 50, "the words drawn at rest: \(Self.told(text))")
            }

            for (shown, name) in [(false, "out"), (true, "in"), (false, "out again")] {
                open.wrappedValue = shown
                host.runtime.pump.turn()
                host.layOut()
                var (frames, larger, blank) = (0, [String](), [String]())
                for _ in 0..<100 {
                    guard split.slide?.target != nil else { break }
                    clock.now += 16
                    host.frame()
                    frames += 1
                    // Told before the ink is read: reading it renders, which lays the page out again.
                    let told = notes.map { Self.told($0) }
                    larger += notes.indices.filter {
                        let (box, slot) = (notes[$0].laidOutFrame, notes[$0].laidOutSlot)
                        return box.width > slot.width + 0.5 || box.height > slot.height + 0.5
                    }.map { told[$0] }
                    blank += notes.indices.filter { Self.ink(notes[$0]) < 50 }.map { told[$0] }
                }
                XCTAssertGreaterThan(frames, 2, "sliding \(name), frames on the way")
                XCTAssertTrue(larger.isEmpty, "sliding \(name), each box where put: \(larger.prefix(3))")
                XCTAssertTrue(blank.isEmpty, "sliding \(name), the words drawn every frame: \(blank.prefix(3))")
                // A second's frames after the slide rests: whatever its end set traveling arrives.
                for _ in 0..<60 {
                    clock.now += 16
                    host.frame()
                }
                Self.assertStandInTheirBoxes(notes, "slid \(name)")
            }
        }
    }

    /// Once a slide on WinUI's own frames rests - the page laid out by WinUI's passes alone, as in an application -
    /// every word of the detail stands in its box: the box where its parent put it, the words no wider than it.
    func testTheDetailsWordsStandInTheirBoxesOnceASlideOnWinUIsFramesRests() throws {
        try onUIThread {
            let open = State(wrappedValue: true)
            let host = Self.samplePageBesideASidebar(open: open, clock: nil)
            let split = try XCTUnwrap(host.views(WinUISidebarView.self).first)
            let notes = (1...4).compactMap { host.view(id: .named("note\($0)")) as? WinUITextView }
            XCTAssertEqual(notes.count, 4)
            host.settle { notes.allSatisfy { $0.laidOutFrame.width > 0 } }
            Self.assertStandInTheirBoxes(notes, "at first")

            for (shown, name) in [(false, "out"), (true, "in"), (false, "out again")] {
                let stood = notes[0].laidOutSlot.width
                open.wrappedValue = shown
                Self.untilTheSlideRests(host, split)
                XCTAssertNotEqual(
                    notes[0].laidOutSlot.width, stood, accuracy: 100, "slid \(name): the notes' room changed")
                Self.assertStandInTheirBoxes(notes, "slid \(name)")
            }
        }
    }

    /// A page that comes as the sidebar over the detail slides out - a group picked from a menu that closes as it
    /// picks - stands its words in their boxes once the slide rests: they stood nowhere as it set out, and the
    /// detail's room stays as it was all the way.
    func testAPageComingAsTheSidebarOverTheDetailSlidesOutStandsItsWords() throws {
        try onUIThread {
            let open = State(wrappedValue: false)
            let path = State(wrappedValue: [Int]())
            let host = WinUIRuntime.running(room: Size(width: 700, height: 808)) {
                SidebarView {
                    Text("Menu words").pageTitle("Menu")
                } detail: {
                    NavigationStack(path.projectedValue) {
                        Text("Words of the home page.").pageTitle("Home")
                    } destination: { _ in
                        VStack {
                            Text("Stacks, grids, layers, scrolling, sizing and transforms.").id("summary")
                            Text("Stack layouts").id("row")
                        }
                        .pageTitle("Layout")
                    }
                }
                .showsSidebar(open.projectedValue)
            }
            let split = try XCTUnwrap(host.views(WinUISidebarView.self).first)
            host.settle { Self.words(split.sidebar, "paneBeside") == "0" }
            open.wrappedValue = true
            host.settle { Self.words(split.sidebar, "paneOpen") == "1" }

            path.wrappedValue = [1]
            open.wrappedValue = false
            Self.untilTheSlideRests(host, split)

            let texts = ["summary", "row"].compactMap { host.view(id: .named($0)) as? WinUITextView }
            XCTAssertEqual(texts.count, 2)
            XCTAssertEqual(Self.words(split.sidebar, "paneOpen"), "0", "the pane closed")
            Self.assertStandInTheirBoxes(texts, "the page picked")
        }
    }

    /// The sidebar beside the detail hidden, the window narrowed or widened, then shown: the detail's words rest in
    /// their boxes, as tall as they are - nothing of the room the detail stood in beside the sidebar before.
    func testTheDetailsWordsRestInTheirBoxesOnceTheSidebarShowsInAResizedWindow() throws {
        try onUIThread {
            let open = State(wrappedValue: true)
            let host = WinUIRuntime.running(room: Size(width: 1500, height: 808)) {
                SidebarView {
                    Text("Menu words").pageTitle("Menu")
                } detail: {
                    Self.notes
                }
                .showsSidebar(open.projectedValue)
            }
            let split = try XCTUnwrap(host.views(WinUISidebarView.self).first)
            let window = try XCTUnwrap(host.window)
            let notes = (1...4).compactMap { host.view(id: .named("note\($0)")) as? WinUITextView }
            XCTAssertEqual(notes.count, 4)
            host.settle { notes.allSatisfy { $0.laidOutFrame.width > 0 } }
            XCTAssertEqual(Self.words(split.sidebar, "paneBeside"), "1", "the sidebar stands beside the detail")
            Self.assertStandInTheirBoxes(notes, "at first")

            for (width, name) in [(1100.0, "narrowed"), (1500, "widened")] {
                open.wrappedValue = false
                Self.untilTheSlideRests(host, split)
                let stood = split.laidOutFrame.width
                window.request(WindowFrameRequest(width: width, height: 808))
                host.settle(until: { abs(split.laidOutFrame.width - stood) > 100 })
                open.wrappedValue = true
                Self.untilTheSlideRests(host, split)
                XCTAssertEqual(Self.words(split.sidebar, "paneOpen"), "1", "\(name), the sidebar shows")
                Self.assertStandInTheirBoxes(notes, name)
            }
        }
    }

    /// With motion reduced, the sidebar beside the detail hidden and shown again: every word of the detail rests in
    /// its box, as tall as its words, framed nowhere.
    func testWithMotionReducedTheDetailsWordsRestInTheirBoxes() throws {
        try onUIThread {
            let open = State(wrappedValue: true)
            let host = WinUIRuntime.running(reducesMotion: true, room: Size(width: 1116, height: 808)) {
                SidebarView {
                    Text("Menu words").pageTitle("Menu")
                } detail: {
                    Self.notes
                }
                .showsSidebar(open.projectedValue)
            }
            let split = try XCTUnwrap(host.views(WinUISidebarView.self).first)
            let notes = (1...4).compactMap { host.view(id: .named("note\($0)")) as? WinUITextView }
            XCTAssertEqual(notes.count, 4)
            host.settle { notes.allSatisfy { $0.laidOutFrame.width > 0 } }

            for (shown, name) in [(false, "hidden"), (true, "shown"), (false, "hidden again")] {
                open.wrappedValue = shown
                Self.untilTheSlideRests(host, split)
                Self.assertStandInTheirBoxes(notes, name)
            }
        }
    }

    /// Runs WinUI's own frames until the sidebar's slide rests and the runtime asks for no more: whatever the slide's
    /// end set moving has arrived - the page laid out by WinUI's passes alone, as in an application.
    @MainActor private static func untilTheSlideRests(_ host: WinUIRuntime, _ split: WinUISidebarView) {
        for _ in 0..<300 {
            WinUITestHost.pump(0.016)
            _ = host.runtime.core.runJobs()
            host.runtime.pump.turn()
            if split.slide?.target == nil, split.slide != nil { break }
        }
        for _ in 0..<300 {
            guard host.frameClock.held else { break }
            WinUITestHost.pump(0.016)
            _ = host.runtime.core.runJobs()
            host.runtime.pump.turn()
        }
        WinUITestHost.pump(0.016)
    }

    /// Texts whose room widens and narrows again - one coming to fit a line, others wrapping at every width - stand
    /// in the boxes their parent gives them, their words laid out there: the room changed with no slide and no motion.
    func testWrappedWordsStandInTheirBoxesAsTheirRoomWidensAndNarrows() {
        onUIThread {
            let width = State(wrappedValue: 747.0)
            let host = WinUIRuntime.running(reducesMotion: true, room: Size(width: 1116, height: 808)) {
                Self.notes.width(width.wrappedValue)
            }
            let notes = (1...4).compactMap { host.view(id: .named("note\($0)")) as? WinUITextView }
            XCTAssertEqual(notes.count, 4)
            host.layOut()
            host.settle { notes.allSatisfy { $0.laidOutFrame.width > 0 } }
            Self.assertStandInTheirBoxes(notes, "narrow")
            for (room, name) in [(1067.0, "widened"), (747.0, "narrowed"), (1067.0, "widened again")] {
                width.wrappedValue = room
                host.runtime.pump.turn()
                host.layOut()
                host.settle { notes.allSatisfy { $0.laidOutSlot.width == room } }
                Self.assertStandInTheirBoxes(notes, name)
            }
        }
    }

    /// Each text stands where its parent put it, its words no wider than their box and in no frame of their own.
    @MainActor private static func assertStandInTheirBoxes(
        _ texts: [WinUITextView], _ name: String, file: StaticString = #filePath, line: UInt = #line
    ) {
        for text in texts {
            let (box, slot) = (text.laidOutFrame, text.laidOutSlot)
            let put = "\(name), where put: \(told(text))"
            XCTAssertEqual(box.height, slot.height, accuracy: 0.5, put, file: file, line: line)
            XCTAssertEqual(box.width, slot.width, accuracy: 0.5, put, file: file, line: line)
            XCTAssertNil(text.wordsFrame, "\(name), no frame left: \(told(text))", file: file, line: line)
            XCTAssertLessThanOrEqual(
                text.laidOutWords.width, box.width + 0.5, "\(name), in its box: \(told(text))", file: file, line: line)
            XCTAssertEqual(
                text.laidOutWords.height, box.height, accuracy: 1, "\(name), as tall as its words: \(told(text))",
                file: file, line: line)
            XCTAssertGreaterThan(ink(text), 50, "\(name), drawn: \(told(text))", file: file, line: line)
        }
    }

    /// How many of a text's points WinUI draws its words over, in its box's first 400 DIPs.
    @MainActor private static func ink(_ text: WinUITextView) -> Int {
        let box = text.laidOutFrame
        let points = stride(from: 1.0, to: box.height, by: 2).flatMap { down in
            stride(from: 1.0, to: min(box.width, 400), by: 2).map { ($0, down) }
        }
        return text.pixels(at: points).filter { $0 >> 24 > 0x40 }.count
    }

    /// Where a text and its words stand, read without drawing it.
    @MainActor private static func told(_ text: WinUITextView) -> String {
        "\(text.text.prefix(16)): box \(text.laidOutFrame) slot \(text.laidOutSlot) asked \(text.askedSize) "
            + "words \(text.laidOutWords) frame \(String(describing: text.wordsFrame)) reach \(text.appliedReach)"
    }

    /// The Gallery's sample page pushed on a stack beside a sidebar shown while `open` holds, in its window's room.
    @MainActor private static func samplePageBesideASidebar(open: State<Bool>, clock: DriverClock?) -> WinUIRuntime {
        WinUIRuntime.running(clock: clock, room: Size(width: 1116, height: 808)) {
            SidebarView {
                Text("Menu words").pageTitle("Menu")
            } detail: {
                NavigationStack(State(wrappedValue: [1]).projectedValue) {
                    Text("Words of a group's page under the sample.").pageTitle("Group")
                } destination: { _ in
                    Grid { Self.samplePage }
                        .ignoresSafeArea(.all)
                        .pageTitle("Sample")
                }
            }
            .showsSidebar(open.projectedValue)
        }
    }

    /// The four notes of the Gallery's State sample, as the page shows them.
    @MainActor private static var notes: some View {
        VStack {
            Text("This view is a value, made afresh whenever the closure around it runs, "
                + "and its @State is declared right on it. The same view at the same place "
                + "keeps its state through every build; nothing is invalidated by hand.")
                .font(.size(12)).textColor(.gray).id("note1")
            Text("A child view borrows a value with @Binding - `$name` lends it - and "
                + "writes through it reach the owner. Lending makes no reader: what makes "
                + "a reader is reading the value inside a closure, and only that closure "
                + "is rebuilt when the value is written.")
                .font(.size(12)).textColor(.gray).id("note2")
            Text("The two rectangles are those two closures drawn. The outlines are "
                + "decoration: the reader is the VStack whose braces the get sits in. "
                + "Increment rebuilds the outer closure and the inner one goes with it, "
                + "which is what `with its parent` means; typing rebuilds the inner "
                + "closure alone and leaves the one around it standing.")
                .font(.size(12)).textColor(.gray).id("note3")
            Text("State lives as long as its owner is held - by the tree, or here by the "
                + "catalog each gallery window keeps, so the count is still here when you "
                + "come back.")
                .font(.size(12)).textColor(.gray).id("note4")
        }
        .spacing(8)
    }

    /// A Gallery sample's page: its summary, an example in its panel, the example's notes, and its Swift.
    @MainActor private static var samplePage: some View {
        ScrollView {
            VStack {
                Text("A view is a value, made again and again - and its @State survives that.")
                    .font(.size(15)).textColor(.gray)
                VStack {
                    VStack {
                        Text("Example").font(.size(13).weight(.bold)).alignment(vertical: .center)
                        ZStack {
                            VStack {
                                Text("This closure reads `counter`").font(.size(11)).letterSpacing(1)
                                Text("Count: 0").font(.size(22)).textAlignment(horizontal: .center)
                                HStack {
                                    Button("Increment") {}
                                    Button("Reset") {}
                                }
                                .spacing(12)
                                .alignment(horizontal: .center)
                                TextField(State(wrappedValue: "").projectedValue).placeholder("And the same for text")
                                Text("Hello, stranger").font(.size(17)).textAlignment(horizontal: .center)
                            }
                            .spacing(14)
                            .padding(16)
                        }
                    }
                    .spacing(8)
                    VStack {
                        Text("Notes").font(.size(13).weight(.bold)).alignment(vertical: .center)
                        Self.notes
                    }
                    .spacing(8)
                    VStack {
                        Text("In Swift").font(.size(13).weight(.bold)).alignment(vertical: .center)
                        Text("var body: some View {\n    ZStack {\n        VStack {\n        }\n    }\n}")
                            .font(.size(12))
                    }
                    .spacing(8)
                }
                .spacing(16)
            }
            .spacing(24)
            .padding(24)
        }
    }

    /// A sidebar slid out stays closed: its pane does not open again, empty, once WinUI tells it closed.
    func testASidebarSlidOutStaysClosed() throws {
        try onUIThread {
            let open = State(wrappedValue: true)
            let host = WinUIRuntime.running(room: WinUITestHost.wideRoom) {
                SidebarView {
                    Text("Menu words").pageTitle("Menu")
                } detail: {
                    Text("Detail words")
                }
                .showsSidebar(open.projectedValue)
            }
            let split = try XCTUnwrap(host.views(WinUISidebarView.self).first)
            host.settle { Self.words(split.sidebar, "paneOpen") == "1" }

            // As the user hides it, by the toggle on the window's title bar.
            let window = try XCTUnwrap(host.window)
            window.titleBar.chose(-2)
            for _ in 0..<120 { host.step() }
            XCTAssertEqual(Self.words(split.sidebar, "paneOpen"), "0", "the pane closed")
            XCTAssertFalse(open.wrappedValue, "and the binding says so")
        }
    }

    /// A sidebar over the detail opens as WinUI opens it, at its whole width, and slides out by its width, frame by
    /// frame, its pane closing once none wide.
    func testASidebarOverTheDetailSlidesOut() throws {
        try onUIThread {
            let open = State(wrappedValue: false)
            let host = WinUIRuntime.running {
                SidebarView {
                    Text("Menu words").pageTitle("Menu")
                } detail: {
                    Text("Detail words")
                }
                .showsSidebar(open.projectedValue)
            }
            let split = try XCTUnwrap(host.views(WinUISidebarView.self).first)
            host.settle { Self.words(split.sidebar, "paneBeside") == "0" }

            open.wrappedValue = true
            host.settle { Self.words(split.sidebar, "paneOpen") == "1" }
            XCTAssertEqual(Double(Self.words(split.sidebar, "paneLength")) ?? 0, 320, accuracy: 0.5, "whole, as it opens")

            open.wrappedValue = false
            var lengths: [Double] = []
            for _ in 0..<60 {
                host.step()
                let length = Double(Self.words(split.sidebar, "paneLength")) ?? -1
                if lengths.last != length { lengths.append(length) }
            }
            XCTAssertTrue(lengths.contains { $0 > 1 && $0 < 319 }, "it slid out through \(lengths)")
            XCTAssertEqual(Self.words(split.sidebar, "paneOpen"), "0", "and closed")
        }
    }

    /// The sidebar's page stands in the pane's height from the first start: a footer under a scroller of many rows
    /// stands inside the window. WinUI lays the pane's content out once in a row sized to what it holds, before the
    /// relay gives that row the pane's height; a StateUI layout inside kept the places of that first layout, and the
    /// footer stood below the window until the pane was closed and opened again.
    func testTheSidebarsFooterStandsInTheWindowFromTheFirstStart() throws {
        try onUIThread {
            let open = State(wrappedValue: true)
            let host = WinUIRuntime.running(room: WinUITestHost.wideRoom) {
                SidebarView {
                    Grid {
                        ScrollView {
                            VStack { ForEach(0..<60) { Text("row \($0)") } }
                        }
                        Text("footer").gridRow(1)
                    }
                    .rows(.fill, .automatic)
                } detail: {
                    Text("detail")
                }
                .showsSidebar(open.projectedValue)
            }
            for _ in 0..<20 { host.step() }
            host.layOut()

            let split = try XCTUnwrap(host.views(WinUISidebarView.self).first)
            let footer = try XCTUnwrap(host.views(WinUITextView.self).first { $0.text == "footer" })
            XCTAssertGreaterThan(footer.frame.height, 0)
            XCTAssertLessThanOrEqual(
                footer.origin.y + footer.frame.height, split.origin.y + split.frame.height + 1,
                "the footer stands below the window")
        }
    }

    /// The sidebar's page follows the window's height: a window made shorter keeps the footer under a scroller of many
    /// rows inside it.
    func testTheSidebarsFooterStaysInAWindowMadeShorter() throws {
        try onUIThread {
            let host = WinUIRuntime.running(room: WinUITestHost.wideRoom) {
                SidebarView {
                    Grid {
                        ScrollView {
                            VStack { ForEach(0..<60) { Text("row \($0)") } }
                        }
                        Text("footer").gridRow(1)
                    }
                    .rows(.fill, .automatic)
                } detail: {
                    Text("detail")
                }
                .showsSidebar(State(wrappedValue: true).projectedValue)
            }
            for _ in 0..<20 { host.step() }
            host.layOut()
            let window = try XCTUnwrap(host.window)
            window.request(WindowFrameRequest(width: WinUITestHost.wideRoom.width, height: 400))
            for _ in 0..<20 { host.step() }
            host.layOut()

            let split = try XCTUnwrap(host.views(WinUISidebarView.self).first)
            let footer = try XCTUnwrap(host.views(WinUITextView.self).first { $0.text == "footer" })
            XCTAssertLessThan(split.frame.height, 450, "the window made shorter")
            XCTAssertLessThanOrEqual(
                footer.origin.y + footer.frame.height, split.origin.y + split.frame.height + 1,
                "the footer stands below the window")
        }
    }

    /// A row of tabs marks the tab the view shows as the tabs change, and what the program changes is no selection
    /// of the user's.
    func testTheRowMarksTheTabShownAsTheTabsChange() throws {
        try onUIThread {
            let tabs = State(wrappedValue: [0, 1, 2])
            let tab = State(wrappedValue: 2)
            let host = WinUIRuntime.running {
                TabView(tabs.wrappedValue) { number in Text("Tab \(number)") }.selection(tab.projectedValue)
            }
            let tabbed = try XCTUnwrap(host.views(WinUITabView.self).first)
            let row: WinUIView = tabbed.tabsShownByWindow ? try XCTUnwrap(host.window).tabRow : tabbed.row
            XCTAssertEqual(Self.selected(row), 2)

            tabs.wrappedValue = [0, 1]
            host.runtime.pump.turn()
            let now = try XCTUnwrap(host.views(WinUITabView.self).first)
            XCTAssertEqual(now.tabs.count, 2)
            XCTAssertEqual(Self.selected(row), now.shownIndex, "the row marks the tab shown")
            XCTAssertEqual(tab.wrappedValue, 2, "and no selection of the user's heard")
        }
    }

    /// A tab asked for past every whole number a host holds - a number past `Int` - names none: the first shows.
    func testATabPastEveryWholeNumberNamesNone() throws {
        try onUIThread {
            let host = WinUIRuntime.running {
                TabView([0, 1]) { number in Text("Tab \(number)") }.setValue(TabViewContract.selectedTab, Int.max)
            }
            let tabbed = try XCTUnwrap(host.views(WinUITabView.self).first)
            XCTAssertEqual(tabbed.shownIndex, 0)
        }
    }

    /// A tab's picture stands as tall as the theme's tab icons and as wide as its shape makes it - an SVG too, which
    /// tells WinUI a size of thousands of pixels: nothing in the tab's template bounds its icon.
    func testATabsPictureStandsAsTallAsTheThemesTabIcons() throws {
        try onUIThread {
            let host = WinUIRuntime.running {
                TabView([0, 1]) { tab in
                    if tab == 0 {
                        Text("Wide").pageTitle("Wide").pageIcon("test_wide.png")
                    } else {
                        Text("Plain").pageTitle("Plain")
                    }
                }
            }
            let tabbed = try XCTUnwrap(host.views(WinUITabView.self).first)
            let row: WinUIView = tabbed.tabsShownByWindow ? try XCTUnwrap(host.window).tabRow : tabbed.row
            host.settle { Self.words(row, "tabIconSizes") == "32x16;" }
            XCTAssertEqual(Self.words(row, "tabIconSizes"), "32x16;", "40 by 20 drawn 16 tall; no picture beside it")
        }
    }

    /// Tabs pushed onto a stack are its last place and name the window by their own title, in the chrome and in the
    /// window's own name - never by what they show: their pages name their tabs alone.
    func testTabsOnAStackNameTheWindowByTheirOwnTitle() throws {
        try onUIThread {
            let path = State(wrappedValue: [Int]())
            let host = WinUIRuntime.running {
                NavigationStack(path.projectedValue) {
                    TitledPage(title: "Items and Cards")
                } destination: { _ in
                    TabView([1, 2]) { number in TitledPage(title: "Example \(number)") }.pageTitle("ItemsView")
                }
            }
            let window = try XCTUnwrap(host.window)
            host.settle { Self.words(window.titleBar, "title") == "Items and Cards" }

            path.wrappedValue = [1]
            host.settle { host.views(WinUITabView.self).first?.tabs.map(\.words) == ["Example 1", "Example 2"] }
            XCTAssertEqual(
                host.views(WinUITabView.self).first?.tabs.map(\.words), ["Example 1", "Example 2"], "pushed")
            XCTAssertEqual(Self.words(window.titleBar, "title"), "ItemsView", "the chrome's title")
            var bytes = [CChar](repeating: 0, count: 64)
            let length = stateui_winui_window_system_title(window.handle, &bytes, Int32(bytes.count))
            XCTAssertEqual(
                String(decoding: bytes.prefix(Int(length)).map { UInt8(bitPattern: $0) }, as: UTF8.self),
                "ItemsView", "the window's own name")
        }
    }

    /// What the relay reads of `view` as `what`.
    @MainActor
    private static func words(_ view: WinUIView, _ what: String) -> String {
        words(view.handle, what)
    }

    /// Whether the bar's second action draws its words in another color than its first. A template's state comes
    /// frames after its control, so a read of a fade waits for it.
    @MainActor
    private static func fades(_ bar: WinUIView) -> Bool {
        let (chosen, faded) = (words(bar, "action 0 wordsColor"), words(bar, "action 1 wordsColor"))
        return !faded.isEmpty && faded != chosen
    }

    /// What the relay reads of the object `handle` holds, as `what` names it; empty for nothing.
    @MainActor
    private static func words(_ handle: StateUIObjectRef, _ what: String) -> String {
        var bytes = [CChar](repeating: 0, count: 128)
        let length = stateui_winui_read(handle, what, &bytes, Int32(bytes.count))
        return String(decoding: bytes.prefix(Int(max(length, 0))).map { UInt8(bitPattern: $0) }, as: UTF8.self)
    }

    /// The place of the tab a row marks; -1 for none.
    @MainActor
    private static func selected(_ row: WinUIView) -> Int {
        var bytes = [CChar](repeating: 0, count: 16)
        let length = stateui_winui_read(row.handle, "selected", &bytes, Int32(bytes.count))
        let words = String(decoding: bytes.prefix(Int(max(length, 0))).map { UInt8(bitPattern: $0) }, as: UTF8.self)
        return Double(words).map { Int($0) } ?? -1
    }

    func testThePagesSearchStandsInTheTitleBarsMiddle() throws {
        try onUIThread {
            let query = State(wrappedValue: "")
            let host = WinUIRuntime.running {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    Text("Root")
                        .toolbar { SearchField(query.projectedValue).id("search") }
                } destination: { _ in Text("Pushed") }
            }
            let bar = try XCTUnwrap(host.window).titleBar
            let field = host.runtime.tree.root?.first(id: .named("search"))?.native as? WinUIElement
            let search = try XCTUnwrap(field?.view?.handle)
            XCTAssertTrue(stateui_winui_title_bar_middle_holds(bar.handle, search))
        }
    }

    /// Words on a bar the tree paints stand light on a dark bar and dark on a light one, where the tree writes no color
    /// for them (`BandTextColor`) - the title, the way back and the actions alike: the bar stands in the dark theme or
    /// the light one, said as a window's theme is (`Theme`).
    func testWordsOnAPaintedBarFollowHowDarkItIs() throws {
        try onUIThread {
            let dark = State(wrappedValue: true)
            let (navy, yellow) = (Color(red: 0, green: 0, blue: 128), Color(red: 255, green: 230, blue: 0))
            let host = WinUIRuntime.running {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    Text("Root")
                } destination: { _ in Text("Pushed") }
                    .barBackground(dark.wrappedValue ? navy : yellow)
            }
            let bar = try XCTUnwrap(host.window).titleBar
            XCTAssertEqual(Theme(rawValue: stateui_winui_title_bar_theme(bar.handle)), .dark, "light on navy")

            dark.wrappedValue = false
            host.settle { Theme(rawValue: stateui_winui_title_bar_theme(bar.handle)) == .light }
            XCTAssertEqual(
                Theme(rawValue: stateui_winui_title_bar_theme(bar.handle)), .light,
                "dark on yellow, once the color traveled")
        }
    }

    /// The menu bar is one of the window's bars: it wears their color, its menus' words the bars' words - the color
    /// written, else light on a dark bar - and the platform's own again where nothing is declared.
    func testTheMenuBarWearsTheBarsColors() throws {
        try onUIThread {
            let painted = State(wrappedValue: true)
            let (navy, yellow) = (Color(red: 0, green: 0, blue: 128), Color(red: 255, green: 230, blue: 0))
            let host = WinUIRuntime.running {
                let stack = NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    Text("Root")
                        .menuBar { Menu("File") { Button("Save") } }
                } destination: { _ in Text("Pushed") }
                return painted.wrappedValue ? stack.barBackground(navy).barForegroundColor(yellow) : stack
            }
            let window = try XCTUnwrap(host.window)
            host.settle { window.menuBarStands }
            XCTAssertEqual(Self.words(window.menuBar, "background"), "#FF000080", "the bars' color")
            XCTAssertEqual(Self.words(window.menuBar, "itemForeground"), "#FFFFE600", "the bars' words")
            XCTAssertEqual(Self.words(window.menuBar, "theme"), "2", "the dark theme of a dark bar")

            painted.wrappedValue = false
            host.settle { Self.words(window.menuBar, "theme") == "0" }
            XCTAssertNotEqual(Self.words(window.menuBar, "background"), "#FF000080", "the platform's own again")
            XCTAssertEqual(Self.words(window.menuBar, "itemForeground"), "")
        }
    }

    /// WinUI keeps no Edit menu of its own: one a page joins holds the field's undoing, clipboard and selection
    /// before the page's own entries, and they act on the words the user typed into though the menu took the focus.
    func testTheEditMenuActsOnTheWordsTypedInto() throws {
        try onUIThread {
            let words = State(wrappedValue: "hello")
            let host = WinUIRuntime.running {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    VStack {
                        TextField(words.projectedValue)
                        Button("Other")
                    }
                    .menuBar { Menu("Edit") { Button("Find") }.joins(.edit) }
                } destination: { _ in Text("Pushed") }
            }
            let window = try XCTUnwrap(host.window)
            host.settle { window.menuBarStands }
            let field = try XCTUnwrap(host.views(WinUITextFieldView.self).first)
            XCTAssertTrue(stateui_winui_focus(field.handle, true), "the field holds the focus")
            host.settle { WinUIEditCommands.typed === field }
            XCTAssertTrue(WinUIEditCommands.typed === field, "the field typed into is kept")
            let other = try XCTUnwrap(host.views(WinUIButtonView.self).first)
            XCTAssertTrue(stateui_winui_focus(other.handle, true), "the focus leaves it, as a menu takes it")

            // The Edit menu's entries in their order, the page's Find after them: Undo is 0, Cut 2, Paste 4, All 6.
            stateui_winui_menus_choose(window.menuBar.handle, 6)
            stateui_winui_menus_choose(window.menuBar.handle, 2)
            host.settle { words.wrappedValue.isEmpty }
            XCTAssertEqual(words.wrappedValue, "", "the words cut")
            stateui_winui_menus_choose(window.menuBar.handle, 4)
            host.settle { words.wrappedValue == "hello" }
            XCTAssertEqual(words.wrappedValue, "hello", "the clipboard's words pasted back")
            stateui_winui_menus_choose(window.menuBar.handle, 0)
            host.settle { words.wrappedValue.isEmpty }
            XCTAssertEqual(words.wrappedValue, "", "the paste undone")
        }
    }

    /// The pane holding a sidebar wears the sidebar page's background, so no room WinUI keeps around the page in it
    /// shows the window's backdrop.
    func testTheSidebarsPaneWearsItsPagesBackground() throws {
        try onUIThread {
            let tone = State(wrappedValue: Color(red: 0, green: 0, blue: 128))
            let host = WinUIRuntime.running {
                SidebarView {
                    TonedSidebar(tone: tone.wrappedValue)
                } detail: {
                    Text("detail")
                }
                .showsSidebar(State(wrappedValue: true).projectedValue)
            }
            let split = try XCTUnwrap(host.views(WinUISidebarView.self).first)
            host.settle { Self.words(split.sidebar, "paneBackground") == "#FF000080" }
            XCTAssertEqual(Self.words(split.sidebar, "paneBackground"), "#FF000080")

            tone.wrappedValue = Color(red: 128, green: 0, blue: 0)
            host.settle { Self.words(split.sidebar, "paneBackground") == "#FF800000" }
            XCTAssertEqual(Self.words(split.sidebar, "paneBackground"), "#FF800000", "and follows it")
        }
    }

    /// A window whose background the application writes shows it behind the detail as beside the sidebar and under
    /// the bars: the card WinUI lays over the detail is clear, its edge the theme's divider. A window left to the
    /// platform keeps WinUI's card.
    func testTheDetailShowsTheWindowsWrittenBackground() throws {
        try onUIThread {
            let written = State(wrappedValue: Material?.some(.blur(.ultraThick)))
            let host = WinUIRuntime.running {
                SidebarView {
                    Text("sidebar")
                } detail: {
                    WindowSessionPage(key: "\(String(describing: written.wrappedValue))") {
                        $0.background = written.wrappedValue
                    }
                }
                .showsSidebar(State(wrappedValue: true).projectedValue)
            }
            let window = try XCTUnwrap(host.window)
            host.settle { Self.words(window.handle, "detailCard") == "#00000000" }
            XCTAssertEqual(Self.words(window.handle, "detailCard"), "#00000000")
            XCTAssertNotEqual(Self.words(window.handle, "divider"), "")
            XCTAssertEqual(Self.words(window.handle, "detailEdge"), Self.words(window.handle, "divider"), "its edge")

            written.wrappedValue = nil
            host.settle { Self.words(window.handle, "detailCard") == "" }
            XCTAssertEqual(Self.words(window.handle, "detailCard"), "", "a window left to the platform keeps WinUI's")
            XCTAssertEqual(Self.words(window.handle, "detailEdge"), "")
        }
    }

    /// The sidebar page stands at the top of the sidebar view: no border of the navigation view's and no margin of its
    /// pane's stands above it, as a band of another tone between the window's bar and the page.
    func testTheSidebarPageStandsAtTheSidebarViewsTop() throws {
        try onUIThread {
            let host = WinUIRuntime.running {
                SidebarView {
                    TonedSidebar(tone: Color(red: 0, green: 0, blue: 128))
                } detail: {
                    Text("detail")
                }
                .showsSidebar(State(wrappedValue: true).projectedValue)
            }
            let split = try XCTUnwrap(host.views(WinUISidebarView.self).first)
            host.settle { host.views(WinUITextView.self).contains { $0.text == "sidebar" && $0.frame.height > 0 } }
            host.layOut()
            let sidebar = try XCTUnwrap(host.views(WinUITextView.self).first { $0.text == "sidebar" })
            XCTAssertEqual(sidebar.origin.y, split.origin.y, accuracy: 0.5, "the page at the sidebar view's top")
        }
    }

    /// The actions on a painted bar stand in its words' color - the one written, else light on a dark bar and dark
    /// on a light one - not in the theme's.
    /// A stack in a sheet brings its page's actions to the card's head as it brings them to a window's bar - at the
    /// head's edges, each group apart, the rest behind "more" - and a press on one runs it.
    func testASheetsHeadShowsItsPagesActions() throws {
        try onUIThread {
            let undone = State(wrappedValue: 0)
            let host = WinUIRuntime.running {
                Text("Beneath").sheet(isPresented: State(wrappedValue: true).projectedValue) {
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        Text("Draft").pageTitle("Draft").id("draft").toolbar {
                            Button("Undo") { undone.wrappedValue += 1 }.placement(at: .start)
                            ToolbarGroup {
                                Button("Save")
                                Button("Add")
                            }
                            Button("Pin")
                            Button("Delete").placement(at: .overflow)
                        }
                    } destination: { _ in Text("Pushed") }
                }
            }
            let page = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("draft")))
            let sheet = try XCTUnwrap(host.controller(of: page)?.sheetForTesting(presenting: try XCTUnwrap(
                page.enclosing(type: .sheet)?.children.first)))
            host.settle { Self.words(sheet, "actions") == "Undo|Save;Add;Pin|Delete" }

            XCTAssertEqual(Self.words(sheet, "actions"), "Undo|Save;Add;Pin|Delete")
            XCTAssertEqual(Self.words(sheet, "close"), "1", "the close button beside them")
            sheet.chose(0)
            host.runtime.pump.turn()
            XCTAssertEqual(undone.wrappedValue, 1, "Undo pressed")
        }
    }

    func testTheBarsActionsStandInItsWordsColor() throws {
        try onUIThread {
            let navy = Color(red: 0, green: 0, blue: 128)
            for (written, words) in [(Color(red: 255, green: 230, blue: 0) as Color?, "#FFFFE600"), (nil, "#FFFFFFFF")] {
                let host = WinUIRuntime.running {
                    let stack = NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        TitledPage(title: "Notes", actions: [ToolbarButton("Scan")])
                    } destination: { _ in Text("Pushed") }
                        .barBackground(navy)
                    return written.map { stack.barForegroundColor($0) } ?? stack
                }
                let bar = try XCTUnwrap(host.window).titleBar
                host.settle { Self.words(bar, "actions") == "|Scan|" }
                XCTAssertEqual(Self.words(bar, "actionWords"), words, "written \(String(describing: written))")
            }
        }
    }

    /// A destructive action stands in the critical color of its bar's own theme - lighter on a dark bar - whatever
    /// color the bar's words take: its words' brush follows the theme, which a brush looked up once would not.
    func testADestructiveActionStandsInTheCriticalColorOfItsBarsTheme() throws {
        try onUIThread {
            var reds: [(red: UInt32, green: UInt32, blue: UInt32)] = []
            for background in [Color(red: 0, green: 0, blue: 128), Color(red: 255, green: 255, blue: 224)] {
                let host = WinUIRuntime.running {
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        TitledPage(
                            title: "Notes", actions: [ToolbarButton("Scan"), ToolbarButton("Delete").role(.destructive)])
                    } destination: { _ in Text("Pushed") }
                        .barBackground(background)
                        .barForegroundColor(Color(red: 255, green: 230, blue: 0))
                }
                let bar = try XCTUnwrap(host.window).titleBar
                host.settle { Self.words(bar, "actions") == "|Scan;Delete|" }
                let words = Self.words(bar, "actionWords").split(separator: ";").map(String.init)
                XCTAssertEqual(words.first, "#FFFFE600", "an action stands in the bar's words' color")
                let argb = try XCTUnwrap(words.count == 2 ? UInt32(words[1].dropFirst(), radix: 16) : nil)
                let red = (red: argb >> 16 & 0xFF, green: argb >> 8 & 0xFF, blue: argb & 0xFF)
                XCTAssertNotEqual(words[1], "#FFFFE600", "the destructive one keeps its own color")
                XCTAssertTrue(red.red > red.green && red.red > red.blue, "the destructive one is red: \(words[1])")
                reds.append(red)
            }
            XCTAssertGreaterThan(reds[0].green, reds[1].green, "lighter on the dark bar than on the light one")
        }
    }

    /// An action that cannot be chosen fades its words on a bar the application paints, as on WinUI's own: its words
    /// stand in another color than an action's that can be chosen - alone on the bar, or on a group's capsule.
    func testADisabledActionsWordsFadeOnAPaintedBar() throws {
        try onUIThread {
            let host = WinUIRuntime.running {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    TitledPage(title: "Notes", actions: [ToolbarButton("Keep"), ToolbarButton("Restore").isEnabled(false)])
                } destination: { _ in Text("Pushed") }
                    .barBackground(Color(red: 0, green: 0, blue: 128))
            }
            let bar = try XCTUnwrap(host.window).titleBar
            host.settle { Self.words(bar, "actions") == "|Keep;!Restore|" && Self.fades(bar) }
            let (chosen, faded) = (Self.words(bar, "action 0 wordsColor"), Self.words(bar, "action 1 wordsColor"))
            XCTAssertFalse(chosen.isEmpty, "words read")
            XCTAssertNotEqual(faded, chosen, "faded: \(faded) beside \(chosen)")

            let grouped = WinUIRuntime.running {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    Text("Notes").pageTitle("Notes").toolbar {
                        ToolbarGroup {
                            Button("Keep")
                            Button("Restore").isEnabled(false)
                        }
                    }
                } destination: { _ in Text("Pushed") }
                    .barBackground(Color(red: 0, green: 0, blue: 128))
            }
            let capsule = try XCTUnwrap(grouped.window).titleBar
            grouped.settle { Self.fades(capsule) }
            let (inGroup, fadedInGroup) = (
                Self.words(capsule, "action 0 wordsColor"), Self.words(capsule, "action 1 wordsColor"))
            XCTAssertEqual(Self.words(capsule, "action 1 capsule"), "on 2", "the two on one capsule")
            XCTAssertNotEqual(fadedInGroup, inGroup, "faded on a capsule: \(fadedInGroup) beside \(inGroup)")
            // An action that could be chosen and no longer can fades as one made so.
            let enabled = State(wrappedValue: true)
            let title = State(wrappedValue: "Notes")
            let turning = WinUIRuntime.running {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    Text("Notes").pageTitle(title.wrappedValue).toolbar {
                        ToolbarGroup {
                            Button("Keep")
                            Button("Restore").isEnabled(enabled.wrappedValue)
                        }
                    }
                } destination: { _ in Text("Pushed") }
                    .barBackground(Material(light: nil, dark: nil))
                    .barForegroundColor(Color(light: Color(hex: 0x1B1A22), dark: Color(hex: 0xF4F2FA)))
            }
            let turned = try XCTUnwrap(turning.window).titleBar
            turning.settle { !Self.words(turned, "action 1 wordsColor").isEmpty }
            let before = Self.words(turned, "action 1 wordsColor")
            enabled.wrappedValue = false
            turning.settle { Self.words(turned, "actions").contains("!Restore") }
            turning.settle { Self.fades(turned) }
            let after = (Self.words(turned, "action 0 wordsColor"), Self.words(turned, "action 1 wordsColor"))
            XCTAssertEqual(before, after.0, "the same color while it could be chosen")
            XCTAssertNotEqual(after.1, after.0, "faded once it cannot be: \(after.1) beside \(after.0)")

            // The bar painted again with its actions as they were - its title changed - keeps the faded one faded.
            title.wrappedValue = "Notes again"
            for _ in 0..<30 { turning.step() }
            let repainted = (Self.words(turned, "action 0 wordsColor"), Self.words(turned, "action 1 wordsColor"))
            XCTAssertNotEqual(repainted.1, repainted.0, "still faded: \(repainted.1) beside \(repainted.0), was \(after)")
        }
    }

    /// An action that cannot be chosen fades its picture as its words fade: WinUI fades a glyph with the words, and
    /// leaves a picture of the application's own as drawn.
    func testADisabledActionsPictureFadesAsItsWords() throws {
        try onUIThread {
            let host = WinUIRuntime.running {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    TitledPage(title: "Notes", actions: [
                        ToolbarButton("Add").icon("test_wide.png").isEnabled(false),
                        ToolbarButton("Scan").icon("test_wide.png"),
                    ])
                } destination: { _ in Text("Pushed") }
            }
            let bar = try XCTUnwrap(host.window).titleBar
            host.settle { Self.words(bar, "actions") == "|!Add;Scan|" }
            let faded = try XCTUnwrap(Double(Self.words(bar, "action 0 iconOpacity")))
            XCTAssertEqual(Double(Self.words(bar, "action 1 iconOpacity")), 1, "one that can be chosen as drawn")
            XCTAssertLessThan(faded, 0.6, "faded")
            XCTAssertGreaterThan(faded, 0.2, "still seen")
        }
    }

    /// An action showing its picture alone stands in the width of WinUI's compact commands, as a Windows
    /// application's toolbar keeps its pictures - 2 of it clear on each side of its fill -; one showing its words
    /// stands as wide as they are.
    func testAPictureAloneStandsAsNarrowAsACompactCommand() throws {
        try onUIThread {
            let host = WinUIRuntime.running {
                Text("Notes").pageTitle("Notes").toolbar {
                    Button(label: { Label("Add", icon: "test_wide.png") })
                    Button(label: { Label("Scan", icon: "test_wide.png") }).shows(.textAndIcon)
                }
            }
            let bar = try XCTUnwrap(host.window).titleBar
            host.settle { Self.words(bar, "actions") == "|Add;Scan|" }
            XCTAssertEqual(Self.words(bar, "action 0 width"), "36", "the picture alone")
            XCTAssertNotEqual(Self.words(bar, "action 1 width"), "36", "the picture with its words")
        }
    }

    /// Groups placed behind "more" are sections of its menu, a line between two - on the title bar and on the bar at
    /// the page's foot.
    func testGroupsBehindTheOverflowAreSectionsOfItsMenu() throws {
        try onUIThread {
            let host = WinUIRuntime.running {
                Text("Notes").pageTitle("Notes")
                    .toolbar {
                        ToolbarGroup {
                            Button("Rename")
                            Button("Move")
                        }
                        .placement(at: .overflow)
                        Button("Delete").placement(at: .overflow)
                    }
                    .toolbar(.bottom) {
                        Button("Share").placement(at: .overflow)
                        Button("Print").placement(at: .overflow)
                    }
            }
            let bar = try XCTUnwrap(host.window).titleBar
            host.settle { Self.words(bar, "bar") != "||" }
            XCTAssertEqual(Self.words(bar, "bar"), "||0,1 2")
            let page = try XCTUnwrap(host.runtime.tree.root?.first(type: .page))
            let foot = try XCTUnwrap(((page.native as? WinUIElement)?.view as? WinUIPageView)?.toolbar)
            XCTAssertEqual(Self.words(foot, "bottomToolbar"), "||0 1")
        }
    }

    /// How the items of a bar's start and end stand in the room its holder gives it, as `what` reads them: the room,
    /// then each item's edge, its right edge in the room, and whether it stands behind its part's own More.
    @MainActor
    private static func fit(
        _ handle: StateUIObjectRef, _ what: String
    ) -> (room: Double, items: [(edge: String, right: Double, behind: Bool)]) {
        let said = WinUIStrings.read { stateui_winui_read(handle, what, $0, $1) }.split(separator: " ")
        guard said.count >= 2, said[0] == "room" else { return (0, []) }
        let items = said.dropFirst(2).map { part in
            let pieces = part.split(separator: ":")
            let behind = pieces[1].hasSuffix("o")
            return (String(pieces[0]), Double(behind ? pieces[1].dropLast() : pieces[1]) ?? -1, behind)
        }
        return (Double(said[1]) ?? 0, items)
    }

    /// Holds a bar's items to their room: each one standing ends inside it, Save stands, and what its start holds
    /// past the room - `stepping` - steps behind that part's More while some of it stands where `some` says.
    private static func expect(
        _ fit: (room: Double, items: [(edge: String, right: Double, behind: Bool)]), allBehind: Bool,
        _ case: String
    ) {
        let standing = fit.items.filter { !$0.behind }
        XCTAssertGreaterThan(fit.room, 0, "\(`case`): laid out")
        XCTAssertTrue(standing.allSatisfy { $0.right <= fit.room + 0.5 }, "\(`case`): inside \(fit.room): \(fit.items)")
        XCTAssertTrue(fit.items.contains { $0.edge == "T" && !$0.behind }, "\(`case`): Save stands: \(fit.items)")
        let start = fit.items.filter { $0.edge == "L" }
        XCTAssertTrue(start.contains { $0.behind }, "\(`case`): what is past the room steps behind More: \(fit.items)")
        if !allBehind {
            XCTAssertTrue(start.contains { !$0.behind }, "\(`case`): what fits stands: \(fit.items)")
        }
    }

    /// WHAT THE FOOT'S START HOLDS PAST ITS ROOM STEPS BEHIND ITS MORE: the foot stands as wide as its page, words
    /// longer than its room or many buttons at its start step behind that part's own More - the words an entry
    /// nobody chooses there - and Save stands inside the window.
    func testWhatTheFootsStartHoldsPastItsRoomStepsBehindItsMore() throws {
        try onUIThread {
            let long = String(repeating: "Synced every file in the list to the server ", count: 4)
            for buttons in [false, true] {
                let host = WinUIRuntime.running {
                    Text("Notes").pageTitle("Notes")
                        .toolbar(.bottom) {
                            if buttons {
                                (1...12).map { Button("Tool \($0)") {}.placement(at: .start) }
                            } else {
                                Text(long).placement(at: .start)
                            }
                            Button("Save") {}
                        }
                }
                defer { host.finish() }
                let page = try XCTUnwrap(host.runtime.tree.root?.first(type: .page))
                let foot = try XCTUnwrap(((page.native as? WinUIElement)?.view as? WinUIPageView)?.toolbar)
                host.settle { Self.fit(foot.handle, "fit").items.contains { $0.edge == "T" && $0.right > 0 } }
                WinUITestHost.pump(0.4)
                Self.expect(Self.fit(foot.handle, "fit"), allBehind: !buttons, buttons ? "buttons" : "words")
            }
        }
    }

    /// The same of the sidebar's part of the bar, on the head over the sidebar's page: its start's long words step
    /// behind its own More, and Save stands inside the pane.
    func testWhatTheSidebarsBarHoldsPastThePanesRoomStepsBehindItsMore() throws {
        try onUIThread {
            let long = String(repeating: "Synced every file in the list to the server ", count: 4)
            let host = WinUIRuntime.running {
                SidebarView {
                    Text("Menu words").pageTitle("Menu")
                        .toolbar {
                            Text(long).placement(at: .start)
                            Button("Save") {}
                        }
                } detail: {
                    Text("Detail words")
                }
                .showsSidebar(State(wrappedValue: true).projectedValue)
            }
            defer { host.finish() }
            let split = try XCTUnwrap(host.views(WinUISidebarView.self).first)
            host.settle { Self.fit(split.sidebar.handle, "paneFit").items.contains { $0.edge == "T" && $0.right > 0 } }
            WinUITestHost.pump(0.4)
            Self.expect(Self.fit(split.sidebar.handle, "paneFit"), allBehind: true, "the pane")
        }
    }

    /// THE SIDEBAR'S LEADING ACTION STANDS AT ITS PANE HEAD'S START, the rest at its end - as a foot's and a toolbar's
    /// in content do.
    func testTheSidebarsLeadingActionStandsAtItsPaneHeadsStart() throws {
        try onUIThread {
            let host = WinUIRuntime.running {
                SidebarView {
                    Text("Menu words").pageTitle("Menu")
                        .toolbar {
                            Button("Bold") {}.placement(at: .start)
                            Button("Save") {}
                        }
                } detail: {
                    Text("Detail words")
                }
                .showsSidebar(State(wrappedValue: true).projectedValue)
            }
            defer { host.finish() }
            let split = try XCTUnwrap(host.views(WinUISidebarView.self).first)
            host.settle {
                let fit = Self.fit(split.sidebar.handle, "paneFit")
                return fit.items.count == 2 && fit.items.allSatisfy { $0.right > 0 }
            }
            WinUITestHost.pump(0.4)
            let fit = Self.fit(split.sidebar.handle, "paneFit")
            let (leading, trailing) = (fit.items.first { $0.edge == "L" }?.right ?? -1, fit.items.first { $0.edge == "T" }?.right ?? -1)

            XCTAssertLessThan(leading, fit.room / 2, "the leading action at the start: \(fit)")
            XCTAssertGreaterThan(trailing, fit.room / 2, "the rest at the end: \(fit)")
        }
    }

    /// AT THE PAGE'S FOOT EVERY BUTTON STANDS BARE: the groups the title bar stands on capsules - a group of one too -
    /// stand at the foot on none, each button clear at rest and filled under the pointer, told apart by room alone.
    func testAtThePagesFootEveryButtonStandsBare() throws {
        try onUIThread {
            let host = WinUIRuntime.running {
                Text("Notes").pageTitle("Notes")
                    .toolbar {
                        ToolbarGroup {
                            Button("Save")
                            Button("Add")
                        }
                        ToolbarGroup { Button("Share") }
                        Button("Sort")
                    }
                    .toolbar(.bottom) {
                        ToolbarGroup {
                            Button("Bold")
                            Button("Italic")
                        }
                        ToolbarGroup { Button("Print") }
                        Button("Clear")
                    }
            }
            let bar = try XCTUnwrap(host.window).titleBar
            host.settle { Self.words(bar, "bar") == "|0,1 2 3|" }
            let page = try XCTUnwrap(host.runtime.tree.root?.first(type: .page))
            let foot = try XCTUnwrap(((page.native as? WinUIElement)?.view as? WinUIPageView)?.toolbar)
            host.settle { Self.words(foot, "bottomToolbar") == "|0,1 2 3|" }

            XCTAssertEqual((0..<4).map { Self.words(bar, "action \($0) capsule") }, ["on 2", "on 2", "on 1", "bare"])
            XCTAssertEqual((0..<4).map { Self.words(foot, "action \($0) capsule") }, ["bare", "bare", "bare", "bare"])
            XCTAssertEqual(Self.words(foot, "bottomToolbar"), "|0,1 2 3|", "its groups still told apart")
        }
    }

    /// Groups stand apart by room alone: the bar draws no line between them, as a Windows application's toolbar.
    func testGroupsStandApartByRoomAlone() throws {
        try onUIThread {
            let host = WinUIRuntime.running {
                Text("Notes").pageTitle("Notes").toolbar {
                    ToolbarGroup {
                        Button("Save")
                        Button("Add")
                    }
                    Button("Sort")
                }
            }
            let bar = try XCTUnwrap(host.window).titleBar
            host.settle { Self.words(bar, "bar") == "|0,1 2|" }
            XCTAssertEqual(Self.words(bar, "barLines"), "0")
        }
    }

    /// The buttons of a group its author declared stand on one capsule, a group of one too, each filled under the
    /// pointer as a capsule of its own; a button declared alone stands bare, filled under the pointer as a rounded
    /// rectangle as high as a capsule - its words beside its picture or not. Each draws its picture as tall as a
    /// bar button's, 16.
    func testADeclaredGroupStandsOnACapsule() throws {
        try onUIThread {
            let host = WinUIRuntime.running {
                Text("Notes").pageTitle("Notes").toolbar {
                    ToolbarGroup {
                        Button(label: { Label("Save", icon: "test_wide.png") })
                        Button(label: { Label("Add", icon: "test_wide.png") })
                    }
                    ToolbarGroup {
                        Button(label: { Label("Share", icon: "test_wide.png") })
                    }
                    Button(label: { Label("Sort", icon: "test_wide.png") })
                    Button(label: { Label("Scan", icon: "test_wide.png") }).shows(.textAndIcon)
                }
            }
            let bar = try XCTUnwrap(host.window).titleBar
            host.settle { Self.words(bar, "actions") == "|Save;Add;Share;Sort;Scan|" }
            XCTAssertEqual((0..<5).map { Self.words(bar, "action \($0) capsule") }, ["on 2", "on 2", "on 1", "bare", "bare"])
            XCTAssertEqual((0..<5).map { Self.words(bar, "action \($0) hover") }, ["32,16", "32,16", "32,16", "32,8", "32,8"])
            host.settle { Self.words(bar, "action 0 pictureHeight") != "0" }
            XCTAssertEqual((0..<5).map { Self.words(bar, "action \($0) pictureHeight") }, Array(repeating: "16", count: 5))
        }
    }

    /// A bar's button opening a menu apart - a split one - or by its click with its arrow rests with no fill and no
    /// border, as the bar's other buttons, its fill coming under the pointer.
    func testAMenusButtonOnTheBarRestsAsTheBarsOthers() throws {
        try onUIThread {
            let host = WinUIRuntime.running {
                Text("Notes").pageTitle("Notes").toolbar {
                    Button("Save") {}.menu { Button("Save a copy") }
                    Menu("Sort") { Button("A to Z") }
                }
            }
            let bar = try XCTUnwrap(host.window).titleBar
            host.settle { Self.words(bar, "actions") == "|Save;Sort|" }
            XCTAssertEqual(Self.words(bar, "action 0 subtle"), "1", "the split one")
            XCTAssertEqual(Self.words(bar, "action 1 subtle"), "1", "the one with its arrow")
            // Centered on the bar, its words the size of a bar button's label.
            XCTAssertEqual(["action 0 standing", "action 1 standing"].map { Self.words(bar, $0) }, ["1,1", "1,1"])
            XCTAssertEqual(["action 0 wordsSize", "action 1 wordsSize"].map { Self.words(bar, $0) }, ["12", "12"])
        }
    }

    /// The keys a window takes - Alt+Left, the Back key, Escape - show in no tip: its content holds them, and a tip
    /// saying them would stand under the pointer over everything the window shows.
    func testTheKeysAWindowTakesShowInNoTip() throws {
        try onUIThread {
            let host = WinUIRuntime.running { VStack { Text("Content") } }
            XCTAssertFalse(stateui_winui_window_shows_keys(try XCTUnwrap(host.window).handle))
        }
    }

    /// The chrome keeps the window's own buttons their room once, at the scale the window stands at: WinUI's title
    /// bar keeps it in pixels as though they were DIPs (microsoft-ui-xaml #10344), which at 200% stands its actions a
    /// caption's width short of the bar's end. The relay finds both columns it caps by name; a template that renames
    /// them fails here.
    func testTheChromeKeepsTheCaptionButtonsTheirRoomOnce() throws {
        try onUIThread {
            let host = WinUIRuntime.running {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    TitledPage(title: "Home", actions: [ToolbarButton("Inspector")])
                } destination: { _ in Text("Pushed") }
            }
            let bar = try XCTUnwrap(host.window).titleBar
            var (kept, room, columns) = (-1.0, 0.0, Int32(0))
            host.settle {
                stateui_winui_title_bar_caption_room(bar.handle, &kept, &room, &columns)
                return kept >= 0 && room > 0
            }
            XCTAssertEqual(columns, 2, "LeftPaddingColumn and RightPaddingColumn, as the bar's template names them")
            XCTAssertGreaterThan(room, 0, "the window has its own buttons")
            XCTAssertEqual(kept, room, accuracy: 0.5, "the room kept is theirs")
        }
    }

    /// A sidebar taller than the window scrolls: its scroller stands in the room the pane has, shorter than what it
    /// holds.
    func testASidebarTallerThanTheWindowScrolls() throws {
        try onUIThread {
            let host = WinUIRuntime.running(room: WinUITestHost.wideRoom) {
                SidebarView {
                    ScrollView {
                        VStack { ForEach(0..<100) { number in Text("Row \(number)") } }
                    }
                } detail: {
                    Text("Detail")
                }
                .showsSidebar(State(wrappedValue: true).projectedValue)
            }
            host.layOut()
            let scroller = try XCTUnwrap(host.views(WinUIScrollView.self).first)
            let rows = try XCTUnwrap(host.views(WinUIStackView.self).first)
            host.settle { scroller.frame.height > 0 && scroller.frame.height < rows.frame.height }

            XCTAssertGreaterThan(scroller.frame.height, 0)
            XCTAssertLessThan(scroller.frame.height, rows.frame.height, "the rows run past the scroller: it scrolls")
        }
    }

    /// A tabbed view in a sidebar view's detail stands its tabs across the detail, beside the sidebar.
    func testATabbedDetailStandsItsTabsAcrossTheDetail() throws {
        try onUIThread {
            let host = WinUIRuntime.running {
                SidebarView {
                    TitledPage(title: "Menu")
                } detail: {
                    TabView([0, 1]) { number in TitledPage(title: "Tab \(number)") }
                }
                .showsSidebar(State(wrappedValue: true).projectedValue)
            }
            let window = try XCTUnwrap(host.window)
            let split = try XCTUnwrap(host.views(WinUISidebarView.self).first)
            XCTAssertFalse(window.tabsStandInWindow)
            XCTAssertTrue(split.detailRow === window.tabRow)
        }
    }

    /// A tabbed detail of a sidebar view the window's anchor holds - a sheet written on the view choosing the
    /// window's arrangement - stands its tabs across the detail as it does with no anchor.
    func testATabbedDetailInTheWindowsAnchorStandsItsTabsAcrossTheDetail() throws {
        try onUIThread {
            let signedIn = State(wrappedValue: true)
            let host = WinUIRuntime.running {
                ViewScope {
                    if signedIn.wrappedValue {
                        SidebarView {
                            TitledPage(title: "Menu")
                        } detail: {
                            TabView([0, 1]) { number in TitledPage(title: "Tab \(number)") }
                        }
                        .showsSidebar(State(wrappedValue: true).projectedValue)
                    } else {
                        NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                            TitledPage(title: "Sign in")
                        } destination: { _ in TitledPage(title: "Next") }
                    }
                }
                .sheet(isPresented: State(wrappedValue: false).projectedValue) { TitledPage(title: "Sheet") }
            }
            let window = try XCTUnwrap(host.window)
            let split = try XCTUnwrap(host.views(WinUISidebarView.self).first)
            XCTAssertTrue(split.detailRow === window.tabRow)
        }
    }

    /// A page that asks for the focus as it appears holds it in a new arrangement of the window - a sidebar view in
    /// place of the stack a sign-in stood on - though the field that held it leaves with that stack.
    func testAPageInANewArrangementHoldsTheFocusItAskedFor() throws {
        try onUIThread {
            let signedIn = State(wrappedValue: false)
            let host = WinUIRuntime.running { Self.signIn(signedIn) }
            let typed = try XCTUnwrap(host.views(WinUITextFieldView.self).first)
            XCTAssertTrue(stateui_winui_focus(typed.handle, true), "the sign-in's field holds the focus")

            signedIn.wrappedValue = true
            for _ in 0..<20 { host.step() }

            let field = try XCTUnwrap(host.views(WinUITextFieldView.self).first)
            XCTAssertFalse(field === typed, "the sign-in has left")
            XCTAssertTrue(stateui_winui_focused(field.handle), "the field the page's handle is on holds the focus")
        }
    }

    /// A closed sidebar holds nothing the keyboard or assistive technology reaches, beside the detail or over it:
    /// its button refuses the focus until the sidebar opens, and again once it has closed.
    func testAClosedSidebarHoldsNothingTheKeyboardReaches() throws {
        try onUIThread {
            for room in [WinUITestHost.room, WinUITestHost.wideRoom] {
                let open = State(wrappedValue: false)
                let host = WinUIRuntime.running(room: room) {
                    SidebarView {
                        Button("Sign out")
                    } detail: {
                        Text("Detail")
                    }
                    .showsSidebar(open.projectedValue)
                }
                let button = try XCTUnwrap(host.views(WinUIButtonView.self).first)
                let takes = { stateui_winui_focus(button.handle, true) }
                open.wrappedValue = false
                for _ in 0..<50 { host.step() }
                XCTAssertFalse(takes(), "closed, \(room.width) wide")

                open.wrappedValue = true
                for _ in 0..<50 { host.step() }
                XCTAssertTrue(takes(), "open, \(room.width) wide")

                open.wrappedValue = false
                for _ in 0..<50 { host.step() }
                XCTAssertFalse(takes(), "closed again, \(room.width) wide")
            }
        }
    }

    /// Tab walks what the window shows and comes back: the chrome's places nothing is written in are no stops.
    func testTabStopsOnlyWhereSomethingShows() throws {
        try onUIThread {
            let host = WinUIRuntime.running {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    TextField(State(wrappedValue: "").projectedValue)
                } destination: { _ in Text("Pushed") }
            }
            let field = try XCTUnwrap(host.views(WinUITextFieldView.self).first)
            XCTAssertTrue(stateui_winui_focus(field.handle, true))

            var stops: [String] = []
            repeat {
                var bytes = [CChar](repeating: 0, count: 128)
                let length = stateui_winui_tab(field.handle, &bytes, Int32(bytes.count))
                stops.append(String(decoding: bytes.prefix(Int(length)).map { UInt8(bitPattern: $0) }, as: UTF8.self))
            } while stops.count < 8 && !stateui_winui_focused(field.handle)
            XCTAssertTrue(stateui_winui_focused(field.handle), "Tab comes back to the field: \(stops)")
            XCTAssertFalse(stops.contains("Microsoft.UI.Xaml.Controls.ContentControl"), "\(stops)")
        }
    }

    /// A sign-in's field on a stack, then a sidebar view whose stack's page keeps a handle on its field.
    @ViewBuilder
    @MainActor
    private static func signIn(_ signedIn: State<Bool>) -> some View {
        if signedIn.wrappedValue {
            SidebarView {
                Text("Menu")
            } detail: {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    FieldWithHandlePage()
                } destination: { _ in Text("Pushed") }
            }
            .showsSidebar(State(wrappedValue: false).projectedValue)
        } else {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                TextField(State(wrappedValue: "").projectedValue)
            } destination: { _ in Text("Pushed") }
        }
    }
}

/// A page that puts the focus in its field as it appears.
private struct FieldWithHandlePage: View {
    @State private var field = Control<TextField>()

    var body: some View {
        let field = self.field
        return VStack {
            TextField(State(wrappedValue: "").projectedValue).control(field)
            Button("Below")
        }
        .onAppearing(policy: .ignoreWhileRunning) { try await field.focus() }
    }
}

/// A page with a title, maybe a log of its phases, the actions it puts on the window's chrome, and whether it hides
/// its navigation bar.
private struct TitledPage: View {
    let title: String
    var log: Received<String>? = nil
    var actions: [ToolbarButton] = []
    var hidesBar = false

    var body: some View {
        Text(title)
            .toolbar { actions }
            .pageTitle(title)
            .showsNavigationBar(!hidesBar)
            .loggingPhases(log, as: title)
    }
}

/// A sidebar page in `tone`.
private struct TonedSidebar: View {
    let tone: Color

    var body: some View {
        Text("sidebar").pageBackground(tone)
    }
}
