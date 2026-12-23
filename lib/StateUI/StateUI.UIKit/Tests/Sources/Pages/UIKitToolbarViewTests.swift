// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIUIKit
import XCTest

/// A page of an editor: words, a toolbar whose items a state takes away, words under it.
private struct EditorPage: View {
    let holds: State<Bool>
    let words: State<String>
    let heard: Received

    var body: some View {
        VStack {
            Text("Above")
            Toolbar {
                if holds.wrappedValue {
                    Button(words.wrappedValue) { heard.values.append("bold") }.id("bold").placement(at: .start)
                    Button("Share") { heard.values.append("share") }.id("share")
                    Button("Clear") { heard.values.append("clear") }.id("clear").placement(at: .overflow)
                }
            }
            .barBackground(.color(.navy))
            .barForegroundColor(.white)
            Text("Below")
        }
        .spacing(10)
    }
}

/// What a test heard, in order.
@MainActor
/// A toolbar read right to left, a leading action and another.
private struct RightToLeftPage: View {
    let heard: Received

    var body: some View {
        VStack {
            Toolbar {
                Button("Bold") { heard.values.append("bold") }.placement(at: .start)
                Button("Share") { heard.values.append("share") }
            }
            .layoutDirection(.rightToLeft)
        }
    }
}

private final class Received {
    var values: [String] = []
}

/// A toolbar standing in content is a toolbar of UIKit's own holding the items a page's foot is made of: as wide as
/// its room and as tall as UIKit's bar, showing its own groups, and no part of its page's bars.
/// Design: docs/design/platforms/uikit/pages.md#a-toolbar-standing-in-content
@MainActor
final class UIKitToolbarViewTests: XCTestCase {
    func testAnUnboundedMeasurementFitsInlineItemsIndependentlyOfItsAssignedWidth() throws {
        let several = State(wrappedValue: false)
        let width = State(wrappedValue: 700.0)
        let host = UIKitRuntime.running(reducesMotion: true) {
            ZStack {
                ZStack {
                    Toolbar {
                        Button {} label: { Label("Save", icon: .save) }
                        if several.wrappedValue {
                            Button {} label: { Label("Open preview", icon: .preview) }
                            Button {} label: { Label("Open alongside", icon: .splitRight) }
                        }
                    }.id("bar")
                }.id("wrapper")
            }.width(width.wrappedValue).height(54)
        }
        defer { host.finish() }
        host.layOut()
        let bar = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("bar"))?.native as? UIKitElement)
        let wrapper = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("wrapper"))?.native as? UIKitElement)
        func natural() -> [Double] { [bar, wrapper].map { $0.measured(width: nil, height: nil).size.width } }
        let one = natural()
        several.wrappedValue = true
        host.runtime.pump.turn()
        host.layOut()
        let three = natural()
        XCTAssertGreaterThan(one[0], 24, "a button and the toolbar's margins, measured \(one)")
        XCTAssertGreaterThan(three[0], one[0] + 45, "three inline buttons: \(three), single: \(one)")
        XCTAssertLessThan(three[0], 450, "the natural size of three icons fits an editor panel")
        XCTAssertEqual(three[1], three[0], accuracy: 1)
        width.wrappedValue = 80
        host.runtime.pump.turn()
        host.layOut()
        XCTAssertEqual(natural(), three, "the width offered to the toolbar does not change the intrinsic width its layout can ask for")
        XCTAssertEqual(bar.measured(width: 80, height: nil).size.width, 80)
    }

    func testTheFirstProgramLayoutReadsThePackedWidthOfItsToolbar() throws {
        var seen: [Double] = []
        let host = UIKitRuntime.running(reducesMotion: true) {
            Grid { Text("Note") }
                .safeAreaInset(edge: .top) {
                    Layout([0]) { _ in
                        ZStack {
                            Toolbar {
                                Button {} label: { Label("Save", icon: .save) }
                                Button {} label: { Label("Preview", icon: .preview) }
                                Button {} label: { Label("Open alongside", icon: .splitRight) }
                            }.id("toolbar")
                        }
                    } placements: { context in
                        let size = context.subviews[0].sizeThatFits()
                        seen.append(size.width)
                        return [Placement(Rect(x: 0, y: 0, width: context.bounds.width, height: size.height))]
                    }
                    .measure { context in
                        let size = context.subviews[0].sizeThatFits()
                        seen.append(size.width)
                        return Size(width: context.proposal.width ?? size.width, height: size.height)
                    }
                }
                .width(700).height(240)
        }
        defer { host.finish() }
        host.layOut()
        host.settle { seen.contains { $0 > 0 } }
        let bar = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("toolbar"))?.native as? UIKitElement)
        let actual = bar.measured(width: nil, height: nil).size.width
        let live = seen.filter { $0 > 0 }
        XCTAssertFalse(live.isEmpty)
        XCTAssertLessThan(actual, 450)
        XCTAssertTrue(live.allSatisfy { abs($0 - actual) < 1 }, "from the first attached measurement: \(live), packed: \(actual)")
    }

    private func running() -> (host: UIKitRuntime, holds: State<Bool>, words: State<String>, heard: Received) {
        let (holds, words, heard) = (State(wrappedValue: true), State(wrappedValue: "Bold"), Received())
        let host = UIKitRuntime.running { EditorPage(holds: holds, words: words, heard: heard) }
        host.layOut()
        return (host, holds, words, heard)
    }

    /// The titles of the bar's own actions, in order.
    private func titles(_ bar: UIKitToolbarView) -> [String] {
        (bar.items ?? []).compactMap { $0.primaryAction?.title }
    }

    /// IT STANDS IN ITS LAYOUT AS WIDE AS ITS ROOM AND AS TALL AS UIKIT'S BAR, between the words above it and below,
    /// its items the ones the foot's builder makes - its More holding what stands behind it.
    func testItStandsInItsLayoutAsWideAsItsRoom() throws {
        let (host, _, _, _) = running()
        defer { host.finish() }
        let bar = try XCTUnwrap(host.views(UIKitToolbarView.self).first)
        let texts = host.views(UIKitTextView.self)
        let room = try XCTUnwrap(bar.superview)

        XCTAssertEqual(bar.frame.width, room.bounds.width, accuracy: 1, "as wide as its room")
        XCTAssertGreaterThanOrEqual(bar.frame.height, 44)
        XCTAssertLessThanOrEqual(bar.frame.height, 50)
        XCTAssertEqual(texts.count, 2)
        // The stack stands them edge to edge at thirds of a point: a sliver of rounding is no overlap.
        let inside = bar.frame.insetBy(dx: 0, dy: 0.5)
        XCTAssertTrue(texts.allSatisfy { !$0.frame.intersects(inside) }, "between its neighbors, over neither")
        XCTAssertEqual(titles(bar), ["Bold", "Share"])
        let more = try XCTUnwrap((bar.items ?? []).first { $0.identifier == UIKitBottomToolbar.moreIdentifier })
        XCTAssertEqual(more.menu?.children.count, 1, "one section behind More")
    }

    /// WHAT CHANGES INSIDE IT SHOWS ITS BAR AGAIN: an item's words; holding nothing it takes no room, and its items
    /// given back stand again.
    func testWhatChangesInsideItShowsItsBarAgain() throws {
        let (host, holds, words, _) = running()
        defer { host.finish() }
        let bar = try XCTUnwrap(host.views(UIKitToolbarView.self).first)

        words.wrappedValue = "Heavy"
        host.runtime.pump.turn()
        host.layOut()
        XCTAssertEqual(titles(bar), ["Heavy", "Share"], "an item's words")

        holds.wrappedValue = false
        host.runtime.pump.turn()
        host.layOut()
        XCTAssertTrue(bar.isHidden, "holding nothing, it stands not shown")
        // The words under it stand one spacing from the words above it, as beside any view hidden.
        let texts = host.views(UIKitTextView.self)
        host.settle { abs(texts[1].frame.minY - texts[0].frame.maxY - 10) < 0.5 }
        XCTAssertEqual(texts[1].frame.minY - texts[0].frame.maxY, 10, accuracy: 0.5, "no room and no spacing of its own")

        holds.wrappedValue = true
        host.runtime.pump.turn()
        host.layOut()
        XCTAssertGreaterThanOrEqual(bar.frame.height, 44)
        XCTAssertEqual(titles(bar), ["Heavy", "Share"])
    }

    /// ITS ITEM PRESSED RUNS - the control a touch on the bar reaches - AND IT WEARS ITS LOOK: its material and
    /// the color of what stands on it.
    func testItsItemRunsAndItWearsItsLook() throws {
        let (host, _, _, heard) = running()
        defer { host.finish() }
        let bar = try XCTUnwrap(host.views(UIKitToolbarView.self).first)
        bar.layoutIfNeeded()
        let hit = bar.hitTest(CGPoint(x: 40, y: bar.bounds.midY), with: nil)
        let control = sequence(first: hit, next: { $0?.superview }).prefix { $0 != nil && $0 !== bar }
            .compactMap { $0 as? UIControl }.first

        try XCTUnwrap(control, "a touch at its first item reaches a control").sendActions(for: .primaryActionTriggered)
        XCTAssertEqual(heard.values, ["bold"])
        XCTAssertEqual(bar.standardAppearance.backgroundColor, UIColor(stateUI: Color.navy.memberValue))
        XCTAssertEqual(bar.foreground, UIColor(stateUI: Color.white.memberValue))
    }

    /// READ RIGHT TO LEFT ITS LEADING ACTION STANDS AT THE RIGHT: a touch at the bar's right end reaches it.
    func testReadRightToLeftItsLeadingActionStandsAtTheRight() throws {
        let heard = Received()
        let host = UIKitRuntime.running { RightToLeftPage(heard: heard) }
        defer { host.finish() }
        let bar = try XCTUnwrap(host.views(UIKitToolbarView.self).first)
        bar.layoutIfNeeded()
        let hit = bar.hitTest(CGPoint(x: bar.bounds.maxX - 40, y: bar.bounds.midY), with: nil)
        let control = sequence(first: hit, next: { $0?.superview }).prefix { $0 != nil && $0 !== bar }
            .compactMap { $0 as? UIControl }.first

        try XCTUnwrap(control, "a touch at its right end reaches a control").sendActions(for: .primaryActionTriggered)
        XCTAssertEqual(heard.values, ["bold"], "the leading action at the right")
    }

    /// A button with a menu keeps its picture behind the bar's overflow, where it is a submenu.
    func testASubmenuBehindTheOverflowKeepsItsButtonsPicture() throws {
        var action = UIKitToolbarAction(
            title: "Save", icon: .icon(.star), isEnabled: true, isDestructive: false, identifier: nil, perform: {}, element: nil)
        XCTAssertNotNil(action.menuAction.image)
        action.menu = UIKitToolbarMenu(opening: .click, entries: [.separator], inOverflow: [.separator])
        let submenu = try XCTUnwrap(action.overflowEntry as? UIMenu)
        XCTAssertEqual(submenu.title, "Save")
        XCTAssertNotNil(submenu.image)
    }
}
