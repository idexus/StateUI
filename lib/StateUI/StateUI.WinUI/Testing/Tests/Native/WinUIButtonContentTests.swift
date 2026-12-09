// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIWinUI
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWinUI
@testable import StateUIWinUIDriver
import StateUIConformance
import XCTest

/// A row of an account: its words, its detail on demand.
private struct AccountPage: View {
    let detail: State<Bool>
    let holds: State<Bool>
    let heard: Received<String>

    var body: some View {
        VStack {
            if holds.wrappedValue {
                Button("My account") { heard.values.append("clicked") }.content {
                    VStack {
                        Text("My account")
                        if detail.wrappedValue { Text("Manage your profile") }
                    }
                }
            } else {
                Button("My account") { heard.values.append("clicked") }
            }
        }
        .horizontalAlignment(.start)
    }
}

/// A row choosing a sorting - a menu's button, or a button with a click of its own and the menu apart - its content
/// on demand.
private struct SortPage: View {
    let splits: Bool
    let holds: State<Bool>
    let heard: Received<String>

    var body: some View {
        VStack {
            if splits, holds.wrappedValue {
                Button("Sort") { heard.values.append("clicked") }.id("row").width(240)
                    .menu { Button("By name") {} }.content { self.parts }
            } else if splits {
                Button("Sort") { heard.values.append("clicked") }.id("row").width(240).menu { Button("By name") {} }
            } else {
                Menu("Sort") { Button("By name") {} }.id("row").width(240).content { self.parts }
            }
        }
        .horizontalAlignment(.start)
    }

    private var parts: Stack {
        HStack {
            Text("Sort")
            Spacer()
            Text("By name")
        }
    }
}

/// A button holding content stands it as its own `Content`, in place of its words, measures by it, and takes the
/// pointer on it as its own.
/// Design: docs/design/platforms/winui/controls.md#a-buttons-content
final class WinUIButtonContentTests: XCTestCase {
    /// THE CONTENT STANDS IN THE BUTTON IN PLACE OF ITS WORDS: the button is larger than its content by its own
    /// room, and grows as its content does.
    func testTheContentStandsInTheButtonAndTheButtonMeasuresByIt() throws {
        try onUIThread {
            let (detail, holds, heard) = (State(wrappedValue: false), State(wrappedValue: true), Received<String>())
            let host = WinUIRuntime.running { AccountPage(detail: detail, holds: holds, heard: heard) }
            let button = try XCTUnwrap(host.views(WinUIButtonView.self).first)
            host.settle { button.frame.width > 0 }
            let content = try XCTUnwrap(host.views(WinUIStackView.self).last)
            let words = try XCTUnwrap(host.views(WinUITextView.self).first)

            XCTAssertNotNil(button.contentLayout)
            XCTAssertGreaterThan(words.frame.width, 0, "the content's words are laid out")
            XCTAssertGreaterThan(button.frame.width, content.frame.width, "the button's own room round it")
            XCTAssertGreaterThan(button.frame.height, content.frame.height)
            XCTAssertLessThan(button.frame.width, content.frame.width + 40, "and no more than its padding")

            let short = button.frame.height
            detail.wrappedValue = true
            host.settle { button.frame.height > short + 8 }
            XCTAssertGreaterThan(button.frame.height, short + 8, "a second line of content: a taller button")
        }
    }

    /// THE POINTER ON THE CONTENT IS THE BUTTON'S, and its press its action.
    func testThePointerOnTheContentIsTheButtons() throws {
        try onUIThread {
            let (detail, holds, heard) = (State(wrappedValue: false), State(wrappedValue: true), Received<String>())
            let host = WinUIRuntime.running { AccountPage(detail: detail, holds: holds, heard: heard) }
            let button = try XCTUnwrap(host.views(WinUIButtonView.self).first)
            host.settle { button.frame.width > 0 }

            XCTAssertTrue(button.hits(button.frame.width / 2, button.frame.height / 2), "over its content")
            XCTAssertTrue(button.press())
            host.settle { !heard.values.isEmpty }
            XCTAssertEqual(heard.values, ["clicked"])
        }
    }

    /// CONTENT GOING MAKES A BUTTON OF WORDS, another one.
    func testContentGoingMakesAButtonOfWords() throws {
        try onUIThread {
            let (detail, holds, heard) = (State(wrappedValue: false), State(wrappedValue: true), Received<String>())
            let host = WinUIRuntime.running { AccountPage(detail: detail, holds: holds, heard: heard) }
            let made = try XCTUnwrap(host.views(WinUIButtonView.self).first)
            XCTAssertEqual(made.text, "", "no words of its own")

            holds.wrappedValue = false
            host.settle { host.views(WinUIButtonView.self).first?.contentLayout == nil }
            let plain = try XCTUnwrap(host.views(WinUIButtonView.self).first)
            XCTAssertFalse(plain === made, "made anew")
            XCTAssertEqual(plain.text, "My account")
        }
    }
    /// A MENU'S BUTTON AND A SPLIT STAND THEIR CONTENT BESIDE THEIR ARROW: WinUI's own drop-down and split buttons
    /// take the content as a button does, lay it out across their inside and keep their arrow's room clear of it.
    func testAMenusButtonAndASplitStandTheirContentBesideTheirArrow() throws {
        try onUIThread {
            for splits in [false, true] {
                let host = WinUIRuntime.running {
                    SortPage(splits: splits, holds: State(wrappedValue: true), heard: Received<String>())
                }
                let button = try XCTUnwrap(host.views(WinUIButtonView.self).first)
                host.settle { button.frame.width > 0 && (host.views(WinUIStackView.self).last?.frame.width ?? 0) > 0 }
                let content = try XCTUnwrap(host.views(WinUIStackView.self).last)

                XCTAssertEqual(button.opening, splits ? .arrow : .click)
                XCTAssertNotNil(button.contentLayout)
                XCTAssertEqual(button.menus, "By name", "its menu its own (splits: \(splits))")
                XCTAssertEqual(button.frame.width, 240, accuracy: 1)
                XCTAssertGreaterThan(content.frame.width, 150, "the content across the button's inside (splits: \(splits))")
                XCTAssertLessThan(content.frame.width, 240 - 28, "its arrow's room kept clear (splits: \(splits))")
            }
        }
    }

    /// A SPLIT MADE ANEW AS ITS CONTENT GOES KEEPS ITS CLICK: the button of words standing in its place runs the
    /// same action.
    func testASplitMadeAnewAsItsContentGoesKeepsItsClick() throws {
        try onUIThread {
            let (holds, heard) = (State(wrappedValue: true), Received<String>())
            let host = WinUIRuntime.running { SortPage(splits: true, holds: holds, heard: heard) }
            let made = try XCTUnwrap(host.views(WinUIButtonView.self).first)
            host.settle { made.frame.width > 0 }
            XCTAssertTrue(made.press())
            host.settle { heard.values == ["clicked"] }
            XCTAssertEqual(heard.values, ["clicked"], "its click with content")

            holds.wrappedValue = false
            host.settle { host.views(WinUIButtonView.self).first?.contentLayout == nil }
            let plain = try XCTUnwrap(host.views(WinUIButtonView.self).first)
            XCTAssertFalse(plain === made, "made anew")
            XCTAssertEqual(plain.opening, .arrow)
            host.settle { plain.frame.width > 0 }
            XCTAssertGreaterThan(plain.frame.width, 0, "the split of words stands")
            XCTAssertTrue(plain.press())
            host.settle { heard.values == ["clicked", "clicked"] }
            XCTAssertEqual(heard.values, ["clicked", "clicked"], "and its click as a split of words")
        }
    }
    /// THE CONTENT WEARS NONE OF THE BUTTON'S WORDS' LOOK: WinUI hands a control's font and color down to what stands
    /// in it, so a button showing content takes no look for the words it does not show - the same words in its
    /// content and beside it measure the same, whatever the button wears, a destructive role too.
    func testTheContentWearsNoneOfTheButtonsWordsLook() throws {
        try onUIThread {
            let host = WinUIRuntime.running {
                VStack {
                    Button("My account") {}
                        .role(.destructive).fontSize(22).fontWeight(.bold).letterSpacing(2).textColor(.red)
                        .content { VStack { Text("Manage your profile").horizontalAlignment(.start) } }
                    Text("Manage your profile").horizontalAlignment(.start)
                    Text("Manage your profile").horizontalAlignment(.start).textColor(.red)
                }
                .horizontalAlignment(.start)
            }
            host.settle { host.views(WinUITextView.self).allSatisfy { $0.frame.width > 0 } }
            let texts = host.views(WinUITextView.self)
            XCTAssertEqual(texts.count, 3)

            XCTAssertEqual(texts[0].frame.width, texts[1].frame.width, accuracy: 1, "as wide as the page's own")
            XCTAssertEqual(texts[0].frame.height, texts[1].frame.height, accuracy: 1, "and as tall")

            // The words' color too: the button's red reaches none of its content's pixels, as red words show some.
            let reddish: @MainActor (WinUITextView) -> Int = { text in
                let (width, height) = (Int(text.frame.width), Int(text.frame.height))
                let points = (1..<max(2, height)).flatMap { down in (1..<max(2, width)).map { (Double($0), Double(down)) } }
                return text.pixels(at: points).filter { pixel in
                    let (alpha, red, green, blue) = (pixel >> 24, (pixel >> 16) & 0xFF, (pixel >> 8) & 0xFF, pixel & 0xFF)
                    return alpha > 0x40 && red > 2 * green + 0x30 && red > 2 * blue + 0x30
                }.count
            }
            XCTAssertGreaterThan(reddish(texts[2]), 20, "red words are read as red")
            XCTAssertEqual(reddish(texts[1]), 0, "the page's words are not")
            XCTAssertEqual(reddish(texts[0]), 0, "nor the content's, whatever color the button's words wear")
        }
    }
}
