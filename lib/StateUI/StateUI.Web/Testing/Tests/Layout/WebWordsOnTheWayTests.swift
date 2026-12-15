// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWeb
import StateUIConformance
import XCTest

/// Words on the way, in a browser's own layout: a view laying out words stands no narrower than they need while its
/// place travels, to a place read at the size the browser gives it.
@MainActor
final class WebWordsOnTheWayTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
    }

    /// A child's place is read at the size the browser lays it out at, a fraction of a pixel included.
    func testAPlaceIsReadAtItsOwnFractionalSize() throws {
        let host = WebRuntime.running {
            VStack {
                Rectangle().width(82.3).height(10.6).horizontalAlignment(.start).id("box")
            }
            .id("stack")
        }
        let node = { (id: String) in
            (host.runtime.tree.root?.first(id: .named(id))?.native as? WebElement)?.view?.node
        }
        host.settle { node("box") != nil && node("stack") != nil }
        let pair = (try XCTUnwrap(node("stack")), try XCTUnwrap(node("box")))
        let place = try XCTUnwrap(WebRelay.places([pair]).first ?? nil)

        XCTAssertEqual(place.width, 82.3, accuracy: 0.01)
        XCTAssertEqual(place.height, 10.6, accuracy: 0.01)
    }

    /// A text whose words lengthen has them laid out once, at the width its box is bound for, standing in the box as
    /// it travels - the box growing its own width and cutting them on the way - and stands them itself once it lands.
    /// Its ground is drawn, so its box cuts its words on the way; a text drawing none stands them whole.
    func testATextsWordsStandAtTheWidthItTravelsTo() throws {
        let clock = DriverClock()
        let long = State(wrappedValue: false)
        let host = WebRuntime.running(clock: clock) {
            VStack {
                Text(long.wrappedValue ? "Text & typing" : "Text").background(.red).horizontalAlignment(.start).id("caption")
            }
            .motionLaw(.eased(.milliseconds(200), curve: .linear))
            .width(300)
            .horizontalAlignment(.start)
            .verticalAlignment(.start)
        }
        let node = { (host.runtime.tree.root?.first(id: .named("caption"))?.native as? WebElement)?.view?.node }
        host.settle { node() != nil }
        let caption = try XCTUnwrap(node())
        let width = { try WebBrowser.number("e.getBoundingClientRect().width", on: caption) ?? -1 }
        let words = { try WebBrowser.number("e.firstElementChild?.getBoundingClientRect().width ?? -1", on: caption) ?? -1 }
        let cut = { try WebBrowser.evaluate("getComputedStyle(e).overflow", on: caption) }
        let start = try width()

        long.wrappedValue = true
        host.step()
        clock.now += 100
        host.frame()
        let (midway, wordsMidway, cutMidway) = (try width(), try words(), try cut())
        clock.now += 200
        host.frame()
        host.step()
        let rests = try width()

        XCTAssertGreaterThan(rests, start + 1, "the caption grew")
        XCTAssertEqual(midway, (start + rests) / 2, accuracy: 1.5, "its box halfway: \(start) to \(rests)")
        XCTAssertEqual(wordsMidway, rests, accuracy: 1, "its words at the width it is bound for")
        XCTAssertEqual(cutMidway, "hidden", "the box cuts its words on the way")
        XCTAssertEqual(try words(), -1, "landed, its words stand in it by themselves")
        XCTAssertNotEqual(try cut(), "hidden", "and nothing is cut")
    }

    /// Words changed again while their box travels are laid out at the width the new words need: they stand on one
    /// line the whole way, as they will at rest - a count rising every frame changes them on every frame.
    func testWordsChangedAgainOnTheWayStandOnOneLine() throws {
        let clock = DriverClock()
        let said = State(wrappedValue: "Text")
        let host = WebRuntime.running(clock: clock) {
            VStack {
                Text(said.wrappedValue).horizontalAlignment(.end).id("caption")
            }
            .motionLaw(.eased(.milliseconds(200), curve: .linear))
            .width(400)
            .horizontalAlignment(.start)
            .verticalAlignment(.start)
        }
        let node = { (host.runtime.tree.root?.first(id: .named("caption"))?.native as? WebElement)?.view?.node }
        host.settle { node() != nil }
        let caption = try XCTUnwrap(node())
        let height = { try WebBrowser.number("e.getBoundingClientRect().height", on: caption) ?? -1 }
        let wordsHeight = {
            try WebBrowser.number("(e.firstElementChild ?? e).getBoundingClientRect().height", on: caption) ?? -1
        }
        let line = try height()

        said.wrappedValue = "Text & typing"
        host.step()
        clock.now += 100
        host.frame()
        said.wrappedValue = "Text & typing, and words wider by far"
        host.step()
        clock.now += 16
        host.frame()
        let onTheWay = try wordsHeight()
        clock.now += 400
        host.frame()
        host.step()

        XCTAssertEqual(onTheWay, line, accuracy: 1, "the new words on one line on the way")
        XCTAssertEqual(try height(), line, accuracy: 1, "and at rest")
    }

    /// A count's words, one digit for another, stand on one line in every frame of their box's travel: the box
    /// changes by a fraction of a pixel, which the host layer holds the words through as they stand, so the box stands
    /// at its slot's size - a box a fraction narrower than its words breaks them a line short on a dense screen.
    func testACountsWordsStandOnOneLineInEveryFrame() throws {
        WebBrowser.ask([("density", .number(2))])
        defer { WebBrowser.ask([("density", .number(1))]) }
        let clock = DriverClock()
        let count = State(wrappedValue: 1)
        let host = WebRuntime.running(clock: clock) {
            VStack {
                Text("\(count.wrappedValue) builds, for counter").font(.size(12)).horizontalAlignment(.end).id("count")
            }
            .motionLaw(.eased(.milliseconds(200), curve: .linear))
            .width(300)
            .horizontalAlignment(.start)
            .verticalAlignment(.start)
        }
        let node = { (host.runtime.tree.root?.first(id: .named("count"))?.native as? WebElement)?.view?.node }
        host.settle { node() != nil }
        let lines = """
            (() => {
              const tops = new Set(), walk = document.createTreeWalker(e, NodeFilter.SHOW_TEXT);
              for (let text = walk.nextNode(); text; text = walk.nextNode()) {
                const range = document.createRange();
                range.selectNodeContents(text);
                for (const line of range.getClientRects()) if (line.width > 0) tops.add(Math.round(line.top));
              }
              return tops.size;
            })()
            """
        var broken: [String] = []
        for next in 2...40 {
            count.wrappedValue = next
            host.step()
            for frame in 0..<14 {
                clock.now += 16
                host.frame()
                if let node = node(), try WebBrowser.number(lines, on: node) != 1 {
                    broken.append("\(next) builds at frame \(frame)")
                }
            }
        }

        XCTAssertEqual(broken, [], "the count's words on one line")
    }

    /// A button whose words lengthen shows them at once, laid out at the width its box is bound for, in its middle,
    /// its box growing its own width the whole way and cutting them on the way - and stands them itself once it lands.
    func testAButtonsGrownWordsShowAtOnceInItsGrowingBox() throws {
        let clock = DriverClock()
        let on = State(wrappedValue: true)
        let host = WebRuntime.running(clock: clock) {
            VStack {
                Button(on.wrappedValue ? "On" : "Switched off").horizontalAlignment(.center).id("button")
            }
            .motionLaw(.eased(.milliseconds(200), curve: .linear))
            .width(300)
            .verticalAlignment(.start)
        }
        let node = { (host.runtime.tree.root?.first(id: .named("button"))?.native as? WebElement)?.view?.node }
        host.settle { node() != nil }
        let button = try XCTUnwrap(node())
        let box = { try WebBrowser.number("e.getBoundingClientRect().width", on: button) ?? -1 }
        let words = "e.querySelector(':scope > span')"
        let wordsWidth = { try WebBrowser.number("\(words).getBoundingClientRect().width", on: button) ?? -1 }
        let middle = {
            try WebBrowser.number(
                "((w, b) => w.left + w.width / 2 - b.left - b.width / 2)(\(words).getBoundingClientRect(), "
                    + "e.getBoundingClientRect())", on: button) ?? -1
        }
        let said = { try WebBrowser.evaluate("\(words).textContent", on: button) }
        let lines = """
            (() => {
              const range = document.createRange();
              range.selectNodeContents(\(words));
              return new Set([...range.getClientRects()].map((line) => Math.round(line.top))).size;
            })()
            """
        let cut = { try WebBrowser.evaluate("getComputedStyle(e).overflow", on: button) }
        let start = try box()

        on.wrappedValue = false
        host.step()
        clock.now += 100
        host.frame()
        let (midway, wordsMidway, middleMidway) = (try box(), try wordsWidth(), try middle())
        let (saidMidway, linesMidway, cutMidway) = (try said(), try WebBrowser.number(lines, on: button), try cut())
        clock.now += 200
        host.frame()
        host.step()
        let rests = try box()

        XCTAssertGreaterThan(rests, start + 10, "the button grew")
        XCTAssertEqual(saidMidway, "Switched off", "midway, its new words")
        XCTAssertEqual(midway, (start + rests) / 2, accuracy: 1.5, "its box halfway: \(start) to \(rests)")
        XCTAssertEqual(wordsMidway, try wordsWidth(), accuracy: 1, "its words at the width they rest at")
        XCTAssertEqual(linesMidway, 1, "on the one line they rest on")
        XCTAssertEqual(middleMidway, 0, accuracy: 1, "in the middle of its box")
        XCTAssertEqual(cutMidway, "hidden", "the box cuts its words on the way")
        XCTAssertNotEqual(try cut(), "hidden", "landed, nothing is cut")
        XCTAssertEqual(
            try WebBrowser.evaluate("\(words).style.marginInlineStart", on: button), "", "its words stand by themselves")
    }

    /// A split button's and a menu's lengthening words stand at the width they rest at on the way, on one line, their
    /// arrow beside them in the box.
    func testAMenusGrownWordsStandAtTheirWidthBesideItsArrow() throws {
        for form in ["split", "menu"] {
            let clock = DriverClock()
            let long = State(wrappedValue: false)
            let host = WebRuntime.running(clock: clock) {
                VStack {
                    if form == "split" {
                        Button(long.wrappedValue ? "Export the file" : "Export") {}.menu { Button("As PDF") {} }
                            .horizontalAlignment(.center).id("button")
                    } else {
                        Menu(long.wrappedValue ? "Share the file" : "Share") { Button("Mail") {} }
                            .horizontalAlignment(.center).id("button")
                    }
                }
                .motionLaw(.eased(.milliseconds(200), curve: .linear))
                .width(300)
                .verticalAlignment(.start)
            }
            let node = { (host.runtime.tree.root?.first(id: .named("button"))?.native as? WebElement)?.view?.node }
            host.settle { node() != nil }
            let button = try XCTUnwrap(node())
            let words = "e.querySelector('.stateui-button > span')"
            let wordsWidth = { try WebBrowser.number("\(words).getBoundingClientRect().width", on: button) ?? -1 }
            let lines = """
                (() => {
                  const range = document.createRange();
                  range.selectNodeContents(\(words));
                  return new Set([...range.getClientRects()].map((line) => Math.round(line.top))).size;
                })()
                """
            // How far a menu's ▾ stands past its words: their end margin and its start margin.
            let arrowGap = """
                parseFloat(getComputedStyle(\(words)).marginInlineEnd)
                    + parseFloat(getComputedStyle(e, '::after').marginInlineStart)
                """
            let arrowInside = """
                (() => {
                  const arrow = e.querySelector('.stateui-split-arrow');
                  const box = e.getBoundingClientRect();
                  return arrow ? Math.round(box.right - arrow.getBoundingClientRect().right) : 0;
                })()
                """

            long.wrappedValue = true
            host.step()
            clock.now += 100
            host.frame()
            let (wordsMidway, linesMidway, arrowMidway) =
                (try wordsWidth(), try WebBrowser.number(lines, on: button), try WebBrowser.number(arrowInside, on: button))
            let gapMidway = try WebBrowser.number(arrowGap, on: button)
            clock.now += 200
            host.frame()
            host.step()

            XCTAssertEqual(wordsMidway, try wordsWidth(), accuracy: 1, "\(form): its words at the width they rest at")
            XCTAssertEqual(linesMidway, 1, "\(form): on the one line they rest on")
            XCTAssertEqual(
                arrowMidway ?? -1, try WebBrowser.number(arrowInside, on: button) ?? -2, accuracy: 0.5,
                "\(form): its arrow at the box's end, as it rests")
            if form == "menu" {
                XCTAssertEqual(
                    gapMidway ?? -1, try WebBrowser.number(arrowGap, on: button) ?? -2, accuracy: 0.5,
                    "menu: its ▾ past its words, as it rests")
            }
        }
    }

    /// A button's lengthening words stand apart from its picture by their gap all the way, its box growing its own
    /// size and cutting them.
    func testAPicturedButtonsWordsStandApartFromItsPictureOnTheWay() throws {
        let clock = DriverClock()
        let long = State(wrappedValue: false)
        let host = WebRuntime.running(clock: clock) {
            VStack {
                Button(long.wrappedValue ? "Information" : "Info") {}.icon(.info).horizontalAlignment(.center).id("button")
            }
            .motionLaw(.eased(.milliseconds(200), curve: .linear))
            .width(300)
            .verticalAlignment(.start)
        }
        let node = { (host.runtime.tree.root?.first(id: .named("button"))?.native as? WebElement)?.view?.node }
        host.settle { node() != nil }
        let button = try XCTUnwrap(node())
        let gap = {
            try WebBrowser.number(
                "e.querySelector(':scope > span').getBoundingClientRect().left"
                    + " - e.querySelector(':scope > img').getBoundingClientRect().right", on: button) ?? -1
        }

        let box = { try WebBrowser.number("e.getBoundingClientRect().width", on: button) ?? -1 }
        let cut = { try WebBrowser.evaluate("getComputedStyle(e).overflow", on: button) }
        let start = try box()

        long.wrappedValue = true
        host.step()
        clock.now += 100
        host.frame()
        let (midway, boxMidway, cutMidway) = (try gap(), try box(), try cut())
        clock.now += 200
        host.frame()
        host.step()
        let rests = try box()

        XCTAssertEqual(midway, try gap(), accuracy: 0.5, "its words past its picture, as they rest")
        XCTAssertGreaterThan(rests, start + 10, "the button grew")
        XCTAssertEqual(boxMidway, (start + rests) / 2, accuracy: 1.5, "its box halfway: \(start) to \(rests)")
        XCTAssertEqual(cutMidway, "hidden", "the box cuts its words on the way")
        XCTAssertNotEqual(try cut(), "hidden", "landed, nothing is cut")
    }

    /// A button whose words come to wrap grows its box down the whole way to the lines they stand on, and shrinks
    /// the whole way back once they are cut short again - the Button sample's "Wrap the long words".
    func testAButtonWhoseWordsComeToWrapGrowsItsHeightTheWholeWay() throws {
        let clock = DriverClock()
        let wraps = State(wrappedValue: false)
        let host = WebRuntime.running(clock: clock) {
            VStack {
                Button("Words enough to stand on more than one line") {}
                    .lineBreak(wraps.wrappedValue ? .wordWrap : .tailTruncation)
                    .width(180)
                    .horizontalAlignment(.center)
                    .id("button")
            }
            .motionLaw(.eased(.milliseconds(200), curve: .linear))
            .width(300)
            .verticalAlignment(.start)
        }
        let node = { (host.runtime.tree.root?.first(id: .named("button"))?.native as? WebElement)?.view?.node }
        host.settle { node() != nil }
        let button = try XCTUnwrap(node())
        let height = { try WebBrowser.number("e.getBoundingClientRect().height", on: button) ?? -1 }
        var stood = try height()

        for (wrap, name) in [(true, "wrapping"), (false, "cut short")] {
            wraps.wrappedValue = wrap
            host.step()
            clock.now += 100
            host.frame()
            let midway = try height()
            clock.now += 200
            host.frame()
            host.step()
            let rests = try height()

            XCTAssertGreaterThan(abs(rests - stood), 10, "\(name), its height changed")
            XCTAssertEqual(midway, (stood + rests) / 2, accuracy: 1.5, "\(name), halfway its box halfway: \(stood) to \(rests)")
            stood = rests
        }
    }

    /// A text whose grid column widens while its words turn to the middle keeps them in their frame the whole way,
    /// their offset in the box growing - never jumping to the middle on the way's first frames.
    /// Its ground is drawn, so its box cuts its words on the way; a text drawing none stands them whole.
    func testAWideningTextsWordsTravelToTheMiddleInTheirFrame() throws {
        let clock = DriverClock()
        let wide = State(wrappedValue: false)
        let host = WebRuntime.running(clock: clock) {
            Grid {
                Text("Words that move to the middle").background(.red)
                    .horizontalTextAlignment(wide.wrappedValue ? .center : .start)
                    .gridColumn(0)
                    .id("words")
            }
            .columns(.proportional(wide.wrappedValue ? 9 : 2), .proportional(1))
            .motionLaw(.eased(.milliseconds(200), curve: .linear))
            .width(600)
            .height(100)
        }
        let node = { (host.runtime.tree.root?.first(id: .named("words"))?.native as? WebElement)?.view?.node }
        host.settle { node() != nil }
        let text = try XCTUnwrap(node())
        let offset = {
            try WebBrowser.number(
                "e.firstElementChild ? e.firstElementChild.getBoundingClientRect().left - e.getBoundingClientRect().left"
                    + " : -1", on: text) ?? -2
        }

        wide.wrappedValue = true
        host.step()
        var offsets: [Double] = []
        for _ in 1...8 {
            clock.now += 20
            host.frame()
            offsets.append(try offset())
        }
        clock.now += 400
        host.frame()
        host.step()

        XCTAssertFalse(offsets.contains(-1), "its words framed every frame of the way: \(offsets)")
        XCTAssertEqual(offsets, offsets.sorted(), "their offset growing toward the middle: \(offsets)")
        XCTAssertGreaterThan(offsets.last ?? 0, offsets.first ?? 0, "on their way: \(offsets)")
        XCTAssertEqual(try offset(), -1, "landed, its words its own")
    }

    /// A sidebar's entries, the chosen one bold: as the choice moves, the words losing their weight - and those
    /// taking it - stand on one line in every frame of their travel.
    func testWordsLosingTheirWeightStandOnOneLineOnTheWay() throws {
        let clock = DriverClock()
        let chosen = State(wrappedValue: 3)
        let names = ["Parcels", "Summary", "Operations", "Users", "Reasons", "Settings", "Użytkownicy", "Powody wad"]
        let host = WebRuntime.running(clock: clock) {
            VStack {
                ForEach(names.indices) { index in
                    HStack {
                        Rectangle().width(20).height(20)
                        Text(names[index]).font(.size(14).weight(chosen.wrappedValue == index ? .bold : .regular))
                            .id("words\(index)")
                    }
                    .spacing(10)
                    .padding(horizontal: 12, vertical: 8)
                    .background(chosen.wrappedValue == index ? Color.lightGray : .transparent)
                }
            }
            .spacing(2)
            .width(240)
        }
        let nodes = { names.indices.compactMap { index in
            (host.runtime.tree.root?.first(id: .named("words\(index)"))?.native as? WebElement)?.view?.node
        } }
        host.settle { nodes().count == names.count }
        // The lines of the words themselves: their text's rectangles, never the box of the frame they stand in.
        let lines = """
            (() => {
              const tops = new Set(), walk = document.createTreeWalker(e, NodeFilter.SHOW_TEXT);
              for (let text = walk.nextNode(); text; text = walk.nextNode()) {
                const range = document.createRange();
                range.selectNodeContents(text);
                for (const line of range.getClientRects()) tops.add(Math.round(line.top));
              }
              return tops.size;
            })()
            """
        var broken: [String] = []
        for next in [0, 6, 7, 1, 2, 4, 5, 3] {
            chosen.wrappedValue = next
            host.step()
            for frame in 0..<30 {
                clock.now += 16
                host.frame()
                for (index, node) in nodes().enumerated() where try WebBrowser.number(lines, on: node) != 1 {
                    broken.append("\(names[index]) at frame \(frame) choosing \(names[next])")
                }
            }
        }

        XCTAssertEqual(broken, [], "every entry on one line")
    }
}
