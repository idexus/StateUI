// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIGTK
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIGTK
@testable import StateUIGTKDriver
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
                Button("My account") { heard.values.append("clicked") } content: { face in
                    VStack {
                        face.text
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

/// A row choosing a sorting: a button with a click of its own and its menu apart.
private struct SortPage: View {
    var body: some View {
        VStack {
            Button("Sort") {} content: { _ in self.parts }.id("row").width(240).menu { Button("By name") {} }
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

/// A button holding content stands it as its own child, in place of its words, measures by it, and its click is
/// its own.
/// Design: docs/design/platforms/gtk/controls.md#a-buttons-content
@MainActor
final class GTKButtonContentTests: XCTestCase {
    private func running() -> (host: GTKRuntime, detail: State<Bool>, holds: State<Bool>, heard: Received<String>) {
        let (detail, holds, heard) = (State(wrappedValue: false), State(wrappedValue: true), Received<String>())
        let host = GTKRuntime.running { AccountPage(detail: detail, holds: holds, heard: heard) }
        host.layOut()
        return (host, detail, holds, heard)
    }

    /// THE CONTENT IS THE BUTTON'S CHILD IN PLACE OF ITS WORDS: the button is larger than its content by its own
    /// room, and grows as its content does.
    func testTheContentIsTheButtonsChildAndTheButtonMeasuresByIt() throws {
        try onUIThread {
            let (host, detail, _, _) = running()
            let button = try XCTUnwrap(host.views(GTKButtonView.self).first)
            let layout = try XCTUnwrap(button.contentLayout)
            let content = try XCTUnwrap(host.views(GTKStackView.self).last)

            XCTAssertTrue(button.child == layout.widget, "the layout is the button's own child")
            XCTAssertNil(button.captionLabel, "no words of its own")
            XCTAssertGreaterThan(content.frame.width, 0, "the content is laid out")
            XCTAssertGreaterThan(button.frame.width, content.frame.width, "the button's own room round it")
            XCTAssertGreaterThan(button.frame.height, content.frame.height)

            let short = button.frame.height
            detail.wrappedValue = true
            host.runtime.pump.turn()
            host.layOut()
            XCTAssertGreaterThan(button.frame.height, short + 8, "a second line of content: a taller button")
        }
    }

    /// THE BUTTON'S CLICK IS ITS OWN, its content over it.
    func testTheButtonsClickIsItsOwn() throws {
        try onUIThread {
            let (host, _, _, heard) = running()
            let button = try XCTUnwrap(host.views(GTKButtonView.self).first)
            let content = try XCTUnwrap(host.views(GTKStackView.self).last)

            XCTAssertEqual(gtk_widget_get_can_target(content.widget), 0, "its content takes no pointer, nor what it holds")
            button.click()
            host.runtime.pump.turn()
            XCTAssertEqual(heard.values, ["clicked"])
        }
    }

    /// CONTENT GOING MAKES A BUTTON OF WORDS, another one.
    func testContentGoingMakesAButtonOfWords() throws {
        try onUIThread {
            let (host, _, holds, _) = running()
            let made = try XCTUnwrap(host.views(GTKButtonView.self).first)
            XCTAssertNotNil(made.contentLayout)

            holds.wrappedValue = false
            host.runtime.pump.turn()
            host.layOut()
            let plain = try XCTUnwrap(host.views(GTKButtonView.self).first)
            XCTAssertFalse(plain === made, "made anew")
            XCTAssertNil(plain.contentLayout)
            XCTAssertEqual(plain.shownWords, "My account")
        }
    }
    /// A SPLIT TAKES THE CONTENT AS ITS OWN CHILD, BESIDE ITS ARROW: libadwaita's split button stands it where its
    /// words would stand, across its inside, the arrow's room kept clear of it.
    func testASplitTakesTheContentBesideItsArrow() throws {
        try onUIThread {
            let host = GTKRuntime.running { SortPage() }
            host.layOut()
            let button = try XCTUnwrap(host.views(GTKButtonView.self).first)
            let layout = try XCTUnwrap(button.contentLayout)
            let content = try XCTUnwrap(host.views(GTKStackView.self).last)

            XCTAssertEqual(button.opening, .arrow)
            XCTAssertTrue(button.child == layout.widget, "the layout is the button's own child")
            XCTAssertEqual(button.frame.width, 240, accuracy: 1)
            XCTAssertGreaterThan(content.frame.width, 150, "the content across the button's inside")
            XCTAssertLessThan(content.frame.width, 240 - 24, "its arrow's room kept clear")
        }
    }
    /// THE CONTENT WEARS NONE OF THE BUTTON'S WORDS' LOOK: the theme writes a button's words heavier and a widget's
    /// children take its font - the same words in a button's content and beside it measure the same, whatever the
    /// button wears, in each form GTK stands a button in.
    func testTheContentWearsNoneOfTheButtonsWordsLook() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                VStack {
                    Button("My account") {} content: { _ in VStack { Text("Manage your profile").horizontalAlignment(.start) } }
                        .font(.size(22).weight(.bold)).letterSpacing(2).textColor(.red)
                    Button("Save") {} content: { _ in VStack { Text("Manage your profile").horizontalAlignment(.start) } }.menu { Button("Save as") {} }
                    Text("Manage your profile").horizontalAlignment(.start)
                }
                .horizontalAlignment(.start)
            }
            host.layOut()
            let texts = host.views(GTKTextView.self)
            XCTAssertEqual(texts.count, 3)
            let page = try XCTUnwrap(texts.last)

            let color: @MainActor (GTKTextView) -> [Float] = { text in
                var color = GdkRGBA()
                gtk_widget_get_color(text.widget, &color)
                return [color.red, color.green, color.blue, color.alpha]
            }
            for (held, form) in zip(texts.dropLast(), ["a button", "a split"]) {
                XCTAssertEqual(held.frame.width, page.frame.width, accuracy: 1, "in \(form), as wide as the page's own")
                XCTAssertEqual(held.frame.height, page.frame.height, accuracy: 1, "and as tall")
                XCTAssertEqual(color(held), color(page), "in \(form), in the page's own color")
            }
        }
    }
}
