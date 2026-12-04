// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
@_spi(Host) import StateUI
@testable import StateUIUIKit
import XCTest

/// A search field as UIKit's own search field holds it: its words hidden in the same control, and the button that
/// empties it.
@MainActor
final class UIKitSearchFieldViewTests: XCTestCase {
    /// A SEARCH FIELD SAYING NOTHING OF ITS BUTTON KEEPS THE PLATFORM'S: it shows it while editing; told not to, it
    /// shows none, and with the word taken back the platform's stands again.
    func testASearchFieldSayingNothingOfItsButtonKeepsThePlatforms() throws {
        let says = State<Bool?>(wrappedValue: nil)
        let host = UIKitRuntime.running {
            VStack {
                if let shows = says.wrappedValue {
                    TextField("tea").kind(.search).showsClearButton(shows).id("search")
                } else {
                    TextField("tea").kind(.search).id("search")
                }
            }
        }
        defer { host.finish() }
        let search = try XCTUnwrap(host.views(UIKitSearchFieldView.self).first)
        XCTAssertEqual(search.clearButtonMode, .whileEditing, "the platform's own")

        says.wrappedValue = false
        host.settle { search.clearButtonMode == .never }
        XCTAssertEqual(search.clearButtonMode, .never, "told not to")
        XCTAssertTrue(host.views(UIKitSearchFieldView.self).first === search, "the same field")

        says.wrappedValue = nil
        host.settle { search.clearButtonMode == .whileEditing }
        XCTAssertEqual(search.clearButtonMode, .whileEditing, "the word taken back")
    }

    /// A SEARCH FIELD HIDES ITS WORDS IN ITS OWN CONTROL: UIKit's search field stands throughout, its words kept,
    /// and a search field again once they show.
    func testASearchFieldHidesItsWordsInItsOwnControl() throws {
        let hidden = State(wrappedValue: false)
        let host = UIKitRuntime.running {
            VStack { TextField("kot").kind(.search).isPassword(hidden.projectedValue).id("search") }
        }
        defer { host.finish() }
        let search = try XCTUnwrap(host.views(UIKitSearchFieldView.self).first)
        XCTAssertFalse(search.isSecureTextEntry)

        hidden.wrappedValue = true
        host.settle { search.isSecureTextEntry }
        XCTAssertTrue(search.isSecureTextEntry, "its words hidden")
        XCTAssertTrue(host.views(UIKitSearchFieldView.self).first === search, "in the search field itself")
        XCTAssertEqual(search.text, "kot")

        hidden.wrappedValue = false
        host.settle { !search.isSecureTextEntry }
        XCTAssertFalse(search.isSecureTextEntry, "shown again")
        XCTAssertEqual(search.text, "kot")
    }
}
