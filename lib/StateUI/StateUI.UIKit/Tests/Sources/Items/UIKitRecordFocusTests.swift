// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
import XCTest
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIUIKit

/// What a handler saw, as a test reads it.
private final class Seen: @unchecked Sendable {
    var values: [String] = []
}

/// A record's field asked for the keyboard the moment the list's scroll to the record returns.
@MainActor
final class UIKitRecordFocusTests: XCTestCase {
    /// A list of fifty thousand records glides to the last, its rows' heights estimated on the way: the scroll
    /// returns once the record's row stands built, so its field takes the keyboard on the handler's next line.
    func testARecordsFieldTakesTheKeyboardAsItsScrollReturns() throws {
        let list = Control<ItemsView<Int>>()
        let last = 49_999
        let field = Control<TextField>()
        let words = State(wrappedValue: "")
        let seen = Seen()
        let host = UIKitRuntime.running(reducesMotion: false) {
            VStack {
                ItemsView(Array(0...last)) { id in
                    if id == last {
                        TextField(words.projectedValue).control(field)
                    } else { Text("Item \(id)").padding(Insets([4, 12, 24][id % 3])) }
                }.height(300).control(list)
                Button("Last", policy: .ignoreWhileRunning) {
                    do {
                        try await list.scroll(to: last)
                        seen.values.append(try await field.focus() ? "focused" : "refused")
                    } catch { seen.values.append("threw \(error)") }
                }
                .id("last")
            }
        }
        defer { host.finish() }
        let items = try XCTUnwrap(host.views(UIKitItemsView.self).first)
        host.settle { !items.collection.visibleCells.isEmpty }

        let button = (host.runtime.tree.root?.first(id: .named("last"))?.native as? UIKitElement)?.view
        let control = try XCTUnwrap(button?.subviewsOrSelf.compactMap { $0 as? UIControl }.first)
        control.sendActions(for: .primaryActionTriggered)
        host.settle {
            host.frame()
            return !seen.values.isEmpty
        }
        XCTAssertEqual(seen.values, ["focused"], "the record's row stood built as the scroll returned")
        XCTAssertTrue(items.collection.subviewsOrSelf.first { $0.isFirstResponder } is UITextField,
                      "the record's field holds the keyboard")
    }
}

private extension UIView {
    /// The view and every view within it.
    var subviewsOrSelf: [UIView] { [self] + subviews.flatMap(\.subviewsOrSelf) }
}
