// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@testable import StateUIWeb
import XCTest

/// A field is as wide as its words or its placeholder, and no narrower than twenty characters and its padding.
@MainActor
final class WebTextInputViewTests: XCTestCase {
    func testAFieldIsAsWideAsItsWordsOrItsPlaceholder() {
        let field = WebTextInputView(.field)
        defer { field.release() }

        field.setPlaceholder("type here")
        XCTAssertEqual(WebPage.attribute(of: field.node, "size"), "9", "its placeholder's characters")

        WebPage.enter("Words longer than the placeholder", into: field.node)
        XCTAssertEqual(WebPage.attribute(of: field.node, "size"), "33", "the words typed")
        XCTAssertEqual(WebPage.attribute(of: field.node, "class"), "stateui-field", "sized by its content where it can be")
    }

    /// An outline nought wide is none at all, the page's own frame neither; a field nothing outlines keeps it.
    func testAnOutlineNoughtWideTakesThePagesFrameAway() {
        let plain = WebTextInputView(.field), own = WebTextInputView(.field)
        defer { plain.release(); own.release() }
        plain.setOutline(stroke: nil, lineWidth: 0, shape: nil)
        own.setOutline(stroke: nil, lineWidth: nil, shape: nil)
        XCTAssertEqual(WebPage.style(of: plain.node, "border"), "none", "no frame")
        XCTAssertEqual(WebPage.style(of: own.node, "border"), "", "the page's own")
    }

    /// A text field hides its words as the browser's password input and is a text input again once they show; a
    /// search field is the browser's search input whatever it is told.
    func testATextFieldHidesItsWordsAndASearchFieldNever() {
        let plain = WebTextInputView(.field), search = WebTextInputView(.search)
        defer { plain.release(); search.release() }
        let types = { [plain, search].map { WebPage.attribute(of: $0.node, "type") } }
        XCTAssertEqual(types(), ["text", "search"])

        plain.setPassword(true)
        search.setPassword(true)
        XCTAssertEqual(types(), ["password", "search"], "the text field hidden, the search field a search's")

        plain.setPassword(false)
        search.setPassword(false)
        XCTAssertEqual(types(), ["text", "search"], "the text field's input again")
    }
}
