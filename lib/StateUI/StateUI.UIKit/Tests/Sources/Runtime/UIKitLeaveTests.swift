// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIUIKit
@_spi(Host) import StateUIConformance
import XCTest

/// A page whose note a click takes away.
private struct NotePage: View {
    @State private var shown = true

    var body: some View {
        VStack {
            if shown {
                Text("note")
            }
            Button("Hide") { shown = false }
        }
    }
}

@MainActor
final class UIKitLeaveTests: XCTestCase {
    /// Every element shown and taken away twice leaves the host holding as many views as the first time.
    @MainActor
    func testEveryElementsViewIsLetGoOfEachTimeItLeaves() throws {
        let driver = UIKitDriver()
        defer { driver.close() }
        // UIKit itself keeps every UIStepper it ever drew (iOS 27): one made by UIKit alone outlives its window too.
        let elements = LeavingWalk.walked.filter { $0 != "Stepper" }
        XCTAssertEqual(try LeavingWalk.outlived(on: driver, elements), [])
    }

    /// A field focused as its host ends lets the keyboard go: kept, it stands over the next test's page, which lays
    /// out above it.
    @MainActor
    func testAFieldFocusedAsItsHostEndsLetsTheKeyboardGo() throws {
        let host = UIKitRuntime.running { TextField("") }
        let field = try XCTUnwrap(host.views(UIKitTextFieldView.self).first)
        XCTAssertTrue(field.becomeFirstResponder(), "the field takes the keyboard")

        host.finish()
        XCTAssertFalse(field.isFirstResponder, "the keyboard went with the host")
    }

    /// An element that leaves the tree lets go of its view: the host holds one view fewer alive, the count its
    /// tally writes.
    @MainActor
    func testAViewIsLetGoOfWhenItsElementLeaves() throws {
        // UIKit autoreleases what it hands back: each pool drained here.
        let host = autoreleasepool { UIKitRuntime.running { NotePage() } }
        defer { host.finish() }
        let before = UIKitElement.liveViewCount

        autoreleasepool {
            XCTAssertEqual(host.views(UIKitTextView.self).count, 1)
            host.views(UIKitButtonView.self).first?.sendActions(for: .primaryActionTriggered)
            host.settle { host.views(UIKitTextView.self).isEmpty }
        }

        XCTAssertEqual(UIKitElement.liveViewCount, before - 1, "the label's view outlived its element")
    }

    /// A SEARCH ON A TOOLBAR IS LET GO OF WITH ITS ELEMENT: the bar stands in a holder of the toolbar's, and neither keeps
    /// the other.
    @MainActor
    func testASearchOnAToolbarIsLetGoOfWhenItsElementLeaves() throws {
        let host = autoreleasepool { UIKitRuntime.running(reducesMotion: true) { SearchedNotePage() } }
        defer { host.finish() }
        weak var bar: UIKitBarSearchView?
        autoreleasepool {
            bar = (host.runtime.tree.root?.first(id: .named("search"))?.native as? UIKitElement)?.view as? UIKitBarSearchView
            host.settle { bar?.window != nil }
            XCTAssertNotNil(bar?.window, "the search stands on its toolbar")
            host.views(UIKitButtonView.self).first?.sendActions(for: .primaryActionTriggered)
            host.settle { host.runtime.tree.root?.first(id: .named("search")) == nil }
        }
        host.settle { bar == nil }
        XCTAssertNil(bar, "the search's bar outlived its element")
    }
}

/// A page whose toolbar in content holds a search, which a click takes away.
private struct SearchedNotePage: View {
    @State private var shown = true
    @State private var query = ""

    var body: some View {
        VStack {
            if shown {
                Toolbar { SearchField($query).id("search") }.width(320)
            }
            Button("Hide") { shown = false }
        }
    }
}
