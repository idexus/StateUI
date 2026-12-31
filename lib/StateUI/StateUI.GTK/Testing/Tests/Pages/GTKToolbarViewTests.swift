// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIGTK
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIGTK
@testable import StateUIGTKDriver
import XCTest

/// A page of an editor: words, a toolbar whose items one state takes away and another hides, words under it.
private struct EditorPage: View {
    let holds: State<Bool>
    let shown: State<Bool>

    var body: some View {
        VStack {
            Text("Above")
            Toolbar {
                if holds.wrappedValue {
                    Button("Bold") {}.id("bold").placement(at: .start)
                    Button("Share") {}.id("share")
                }
            }
            .barBackground(.color(.navy))
            .barForegroundColor(.white)
            .isVisible(shown.projectedValue)
            Text("Below")
        }
        .spacing(10)
        .width(400)
        .alignment(horizontal: .start)
    }
}

/// A toolbar standing in content is the bar a page's foot stands, as a view GTK's layout places: as wide as its
/// room, between its neighbors, on the ground and in the color it is given, and gone while it holds nothing.
/// Design: docs/design/platforms/gtk/pages.md#a-toolbar-standing-in-content
@MainActor
final class GTKToolbarViewTests: XCTestCase {
    func testStatusAndActionBarsHaveTheSameHeight() throws {
        try onUIThread {
            let host = GTKRuntime.running(reducesMotion: true) {
                VStack {
                    Toolbar { Text("Version").placement(at: .start); Text("Desktop") }
                    Toolbar { Text("Ready").placement(at: .start); Button("Save") {} }
                }.width(540)
            }
            host.layOut()
            let bars = host.views(GTKToolbarView.self)
            let status = try XCTUnwrap(bars.first)
            let actions = try XCTUnwrap(bars.last)
            XCTAssertEqual(bars.count, 2)
            XCTAssertGreaterThan(actions.placedFrame.height, 0)
            XCTAssertEqual(status.placedFrame.height, actions.placedFrame.height, accuracy: 0.5)
        }
    }

    /// IT STANDS IN ITS LAYOUT AS WIDE AS ITS ROOM, between the words above it and below, its two items on it, one
    /// at each edge; it wears its ground, and its items stand in its color inside its band; holding nothing it
    /// takes no room and draws nothing, and its items given back stand again.
    func testItStandsInItsLayoutWearsItsLookAndLeavesWhileEmpty() throws {
        try onUIThread {
            let (holds, shown) = (State(wrappedValue: true), State(wrappedValue: true))
            let host = GTKRuntime.running(reducesMotion: true) { EditorPage(holds: holds, shown: shown) }
            host.layOut()
            let toolbar = try XCTUnwrap(host.views(GTKToolbarView.self).first)
            let texts = host.views(GTKTextView.self)
            let bottom = { (view: GTKView) in view.placedFrame.y + view.placedFrame.height }

            XCTAssertEqual(toolbar.placedFrame.width, 400, accuracy: 1, "as wide as its room")
            XCTAssertGreaterThan(toolbar.placedFrame.height, 30)
            XCTAssertEqual(texts.count, 2)
            XCTAssertLessThanOrEqual(bottom(texts[0]), toolbar.placedFrame.y + 0.5)
            XCTAssertGreaterThanOrEqual(texts[1].placedFrame.y, bottom(toolbar) - 0.5)
            XCTAssertEqual(toolbar.bar.buttons.count, 2)
            XCTAssertEqual(toolbar.bar.groupsForTesting(atStart: true).count, 1)
            XCTAssertEqual(toolbar.bar.groupsForTesting(atStart: false).count, 1)
            XCTAssertNotEqual(gtk_widget_has_css_class(toolbar.bar.widget, "stateui-bar-b000080FF-fFFFFFFFF"), 0)
            let ground = toolbar.pixels(at: [(200, 2), (200, 20)])
            XCTAssertTrue(ground.allSatisfy { near($0, 0xFF00_0080) }, "its ground, its band's line gone: \(ground)")
            XCTAssertEqual(
                GTKDriver.color(of: toolbar.bar.itemsHolderForTesting), .white,
                "its items stand in its color: its band hands the bar's down")

            let standing = texts[1].placedFrame.y
            holds.wrappedValue = false
            host.settle { abs(texts[1].placedFrame.y - bottom(texts[0]) - 10) < 0.5 }
            XCTAssertTrue(toolbar.bar.actions.isEmpty)
            XCTAssertEqual(gtk_widget_get_visible(toolbar.widget), 0, "holding nothing, it stands not shown")
            XCTAssertLessThan(texts[1].placedFrame.y, standing, "what stood under it closes up")
            XCTAssertEqual(
                texts[1].placedFrame.y - bottom(texts[0]), 10, accuracy: 0.5, "no room and no spacing of its own")

            holds.wrappedValue = true
            host.settle { gtk_widget_get_visible(toolbar.widget) != 0 && texts[1].placedFrame.y >= standing }
            XCTAssertNotEqual(gtk_widget_get_visible(toolbar.widget), 0)
            XCTAssertGreaterThan(toolbar.placedFrame.height, 30)
            XCTAssertEqual(toolbar.bar.buttons.count, 2)
        }
    }

    /// STANDING ON NO GROUND OF ITS OWN IT TAKES THE CONTENT'S: its band paints nothing, as libadwaita stands an
    /// action bar inside a toolbar view, and its items stand in the color the words beside it do.
    func testGivenNoGroundItStandsOnTheContents() throws {
        try onUIThread {
            let host = GTKRuntime.running(reducesMotion: true) {
                VStack {
                    Text("Above")
                    Toolbar { Button("Bold") {}.id("bold") }
                }
                .width(400)
            }
            host.layOut()
            let toolbar = try XCTUnwrap(host.views(GTKToolbarView.self).first)
            let words = try XCTUnwrap(host.views(GTKTextView.self).first)

            XCTAssertGreaterThan(toolbar.placedFrame.height, 30)
            XCTAssertEqual(
                GTKDriver.color(of: toolbar.bar.itemsHolderForTesting), GTKDriver.color(of: words.widget),
                "the content's color")
            XCTAssertEqual(toolbar.pixels(at: [(200, 0), (200, 20)]), [0, 0], "its band paints no ground and no line")
        }
    }

    /// HIDDEN BY ITS OWNER IT STAYS HIDDEN, whatever its items do: holding something is no say that it shows.
    func testHiddenItStaysHiddenAsItsItemsChange() throws {
        try onUIThread {
            let (holds, shown) = (State(wrappedValue: true), State(wrappedValue: true))
            let host = GTKRuntime.running(reducesMotion: true) { EditorPage(holds: holds, shown: shown) }
            host.layOut()
            let toolbar = try XCTUnwrap(host.views(GTKToolbarView.self).first)
            XCTAssertNotEqual(gtk_widget_is_visible(toolbar.widget), 0)

            shown.wrappedValue = false
            host.settle { gtk_widget_is_visible(toolbar.widget) == 0 }
            XCTAssertEqual(gtk_widget_is_visible(toolbar.widget), 0, "hidden as its owner says")

            holds.wrappedValue = false
            host.settle { toolbar.bar.actions.isEmpty }
            holds.wrappedValue = true
            host.settle { !toolbar.bar.actions.isEmpty }
            XCTAssertEqual(toolbar.bar.buttons.count, 2)
            XCTAssertEqual(gtk_widget_is_visible(toolbar.widget), 0, "its items changing show it no more")
        }
    }
}
