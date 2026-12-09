// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAndroid
import StateUIConformance
import CStateUIAndroid
import XCTest

/// A row of an account: its words, its detail on demand.
private struct AccountPage: View {
    let detail: State<Bool>
    let holds: State<Bool>
    let heard: Received<String>

    var body: some View {
        VStack {
            if holds.wrappedValue {
                Button("My account") { heard.values.append("clicked") }
                    .onPressed { heard.values.append("pressed") }
                    .content {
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

/// A row choosing a sorting: a menu's button, or a button with a click of its own and the menu apart.
private struct SortPage: View {
    let splits: Bool

    var body: some View {
        VStack {
            if splits {
                Button("Sort") {}.id("row").width(240).menu { Button("By name") {} }.content { self.parts }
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

/// A button holding content is placed as a layout holding Android's own button and, over it, the content inside the
/// button's padding; the button under the content takes the hand.
/// Design: docs/design/platforms/android/controls.md#a-buttons-content
final class AndroidButtonContentTests: XCTestCase {
    static var allTests: [(String, (AndroidButtonContentTests) -> () throws -> Void)] {
        [
            ("testTheContentStandsOverTheButtonInsideItsPadding", testTheContentStandsOverTheButtonInsideItsPadding),
            ("testTheButtonGrowsWithItsContent", testTheButtonGrowsWithItsContent),
            ("testTheHandOnTheContentIsTheButtons", testTheHandOnTheContentIsTheButtons),
            ("testContentGoingMakesAButtonOfWords", testContentGoingMakesAButtonOfWords),
            ("testTheContentKeepsClearOfTheMenusArrow", testTheContentKeepsClearOfTheMenusArrow),
        ]
    }

    @MainActor
    private static func running(
        detail: Bool = false, holds: Bool = true
    ) -> (host: AndroidRuntime, detail: State<Bool>, holds: State<Bool>, heard: Received<String>) {
        let (detail, holds, heard) = (State(wrappedValue: detail), State(wrappedValue: holds), Received<String>())
        let host = AndroidRuntime.running(reducesMotion: true) { AccountPage(detail: detail, holds: holds, heard: heard) }
        host.layOut()
        return (host, detail, holds, heard)
    }

    /// The button's padding across and down, in pixels.
    @MainActor
    private static func padding(of button: AndroidButtonView) -> (across: Int32, down: Int32) {
        (Java.callInt(button.reference, JavaAPI.getPaddingLeft) + Java.callInt(button.reference, JavaAPI.getPaddingRight),
         Java.callInt(button.reference, JavaAPI.getPaddingTop) + Java.callInt(button.reference, JavaAPI.getPaddingBottom))
    }

    /// THE CONTENT STANDS OVER THE BUTTON INSIDE ITS PADDING: the holder is as large as the content and the padding
    /// ask, the button the whole of it, and the button writes no words of its own.
    func testTheContentStandsOverTheButtonInsideItsPadding() throws {
        try onMainActor {
            let (host, _, _, _) = Self.running()
            let button = try XCTUnwrap(host.views(AndroidButtonView.self).first)
            let holder = try XCTUnwrap(button.contentHolder)
            let words = try XCTUnwrap(host.views(AndroidTextView.self).first)
            let content = try XCTUnwrap(host.views(AndroidStackView.self).last)
            let room = Self.padding(of: button)

            XCTAssertEqual(button.frame.width, content.frame.width + room.across, accuracy: 1)
            XCTAssertEqual(button.frame.height, content.frame.height + room.down, accuracy: 1)
            XCTAssertEqual(Java.callInt(button.reference, TestJava.getWidth), holder.frame.width, "the button the whole of it")
            XCTAssertEqual(Java.callInt(button.reference, TestJava.getHeight), holder.frame.height)
            XCTAssertEqual(content.frame.x, Java.callInt(button.reference, JavaAPI.getPaddingLeft), accuracy: 1)
            XCTAssertGreaterThan(words.frame.width, 0, "the content's words are laid out")
            XCTAssertEqual(Java.callInt(button.reference, TestJava.getTextLength), 0, "no words of its own")
        }
    }

    /// THE BUTTON GROWS WITH ITS CONTENT: what its holder measured is forgotten as something in it changes.
    func testTheButtonGrowsWithItsContent() throws {
        try onMainActor {
            let (host, detail, _, _) = Self.running()
            let button = try XCTUnwrap(host.views(AndroidButtonView.self).first)
            let short = button.frame.height

            detail.wrappedValue = true
            host.runtime.pump.turn()
            host.layOut()
            XCTAssertGreaterThan(button.frame.height, short + 16, "a second line of content: a taller button")
        }
    }

    /// THE HAND ON THE CONTENT IS THE BUTTON'S: a finger down on the words inside it is the button's press, and its
    /// click its action.
    func testTheHandOnTheContentIsTheButtons() throws {
        try onMainActor {
            let (host, _, _, heard) = Self.running()
            let button = try XCTUnwrap(host.views(AndroidButtonView.self).first)
            let holder = try XCTUnwrap(button.contentHolder)
            let (width, height) = (Float(holder.frame.width), Float(holder.frame.height))

            holder.touch(0, x: width / 2, y: height / 2)
            XCTAssertEqual(heard.values, ["pressed"], "the finger on the content presses the button")
            holder.touch(1, x: width / 2, y: height / 2)
            button.click()
            XCTAssertEqual(heard.values.last, "clicked")
        }
    }

    /// CONTENT GOING MAKES A BUTTON OF WORDS, another one.
    func testContentGoingMakesAButtonOfWords() throws {
        try onMainActor {
            let (host, _, holds, _) = Self.running()
            let made = try XCTUnwrap(host.views(AndroidButtonView.self).first)
            XCTAssertNotNil(made.contentHolder)

            holds.wrappedValue = false
            host.runtime.pump.turn()
            host.layOut()
            let plain = try XCTUnwrap(host.views(AndroidButtonView.self).first)
            XCTAssertFalse(plain === made, "made anew")
            XCTAssertNil(plain.contentHolder)
            XCTAssertGreaterThan(Java.callInt(plain.reference, TestJava.getTextLength), 0, "its words again")
        }
    }
    /// THE CONTENT KEEPS CLEAR OF THE ARROW A MENU OPENS BY: a mark's room and a split's arrow's are the button's
    /// right padding's, and the content stands inside the padding, across the rest of the button.
    func testTheContentKeepsClearOfTheMenusArrow() throws {
        try onMainActor {
            for splits in [false, true] {
                let host = AndroidRuntime.running(reducesMotion: true) { SortPage(splits: splits) }
                host.layOut()
                let button = try XCTUnwrap(host.views(AndroidButtonView.self).first)
                let content = try XCTUnwrap(host.views(AndroidStackView.self).last)
                let left = Java.callInt(button.reference, JavaAPI.getPaddingLeft)
                let right = Java.callInt(button.reference, JavaAPI.getPaddingRight)

                XCTAssertEqual(button.opening, splits ? .arrow : .click)
                XCTAssertGreaterThan(right, left, "the arrow's room in the right padding (splits: \(splits))")
                XCTAssertEqual(content.frame.x, left, accuracy: 1)
                XCTAssertEqual(content.frame.x + content.frame.width, button.frame.width - right, accuracy: 1,
                               "the content up to the arrow's room (splits: \(splits))")
                XCTAssertGreaterThan(content.frame.width * 2, button.frame.width, "across the button's inside")
            }
        }
    }
}
