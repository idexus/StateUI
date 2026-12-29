// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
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
            Text("Below")
        }
        .spacing(10)
        .width(400)
        .alignment(horizontal: .start)
    }
}

/// What a test heard, in order.
@MainActor
private final class Received {
    var values: [String] = []
}

/// A toolbar read right to left, a leading action and another.
private struct RightToLeftPage: View {
    var body: some View {
        VStack {
            Toolbar {
                Button("Bold") {}.id("bold").placement(at: .start)
                Button("Share") {}.id("share")
            }
            .layoutDirection(.rightToLeft)
        }
        .width(400)
        .alignment(horizontal: .start)
    }
}

/// A toolbar standing in content is the strip a page's foot stands, laid out as a view: as wide as its room and
/// as tall as the strip, showing its own groups, and nothing of a foot.
/// Design: docs/design/platforms/appkit/runtime.md#a-toolbar-standing-in-content
@MainActor
final class AppKitToolbarViewTests: XCTestCase {
    func testItemLooksFollowGroupsAndKeepTheirControlsAndOverflow() throws {
        let look = State(wrappedValue: BarItemLook.automatic)
        let locked = State(wrappedValue: false)
        let heard = Received()
        let host = AppKitRuntime.running {
            VStack {
                Toolbar {
                    ToolbarGroup {
                        Button("Add") { heard.values.append("add") }
                        Button("Edit") {}
                    }
                    .placement(at: .start)
                    Toggle("Lock", isOn: locked.projectedValue)
                    Button("Clear") { heard.values.append("clear") }.placement(at: .overflow)
                }
                .barItemLook(look.projectedValue)
            }
            .width(400)
        }
        defer { host.finish() }
        let bar = try strip(host)
        let buttons = AppKitRuntime.views(NSButton.self, in: bar)
        let add = try XCTUnwrap(buttons.first { $0.title == "Add" })
        let edit = try XCTUnwrap(buttons.first { $0.title == "Edit" })
        let toggle = try XCTUnwrap(buttons.first { $0.title == "Lock" })
        for choice in [BarItemLook.glass, .rounded, .plain, .glass, .automatic] {
            look.wrappedValue = choice
            host.runtime.pump.turn()
            host.displayFrameForTesting()
            bar.window?.contentView?.layoutSubtreeIfNeeded()
            let glass = bar.subviews.compactMap { $0 as? NSGlassEffectView }
            let boxes = bar.subviews.compactMap { $0 as? NSBox }
            XCTAssertEqual(glass.count, choice == .glass ? 3 : 0)
            XCTAssertEqual(boxes.count, choice == .rounded ? 3 : 0)
            XCTAssertTrue(add.window === bar.window && toggle.window === bar.window)
            let grounds: [NSView] = glass + boxes
            let group = add.convert(add.bounds, to: bar).union(edit.convert(edit.bounds, to: bar))
            if !grounds.isEmpty {
                XCTAssertEqual(grounds.filter { $0.frame.contains(group) }.count, 1)
                XCTAssertTrue(grounds.allSatisfy { bar.bounds.contains($0.frame) })
            }
        }
        add.performClick(nil)
        toggle.performClick(nil)
        bar.chooseForTesting(try XCTUnwrap(bar.overflowMenuForTesting.items.first))
        XCTAssertTrue(locked.wrappedValue)
        XCTAssertEqual(heard.values, ["add", "clear"])
    }

    private func running(holds: Bool = true) -> (host: AppKitRuntime, holds: State<Bool>, words: State<String>, heard: Received) {
        let (holds, words, heard) = (State(wrappedValue: holds), State(wrappedValue: "Bold"), Received())
        let host = autoreleasepool { AppKitRuntime.running { EditorPage(holds: holds, words: words, heard: heard) } }
        return (host, holds, words, heard)
    }

    private func strip(_ host: AppKitRuntime) throws -> AppKitBottomToolbar {
        let strip = try XCTUnwrap(host.nativeViews(AppKitBottomToolbar.self).first)
        strip.window?.contentView?.layoutSubtreeIfNeeded()
        return strip
    }

    /// IT STANDS IN ITS LAYOUT AS WIDE AS ITS ROOM AND AS TALL AS THE STRIP, between the words above it and below,
    /// its items at its two ends and behind its More.
    func testItStandsInItsLayoutAsWideAsItsRoom() throws {
        let (host, _, _, _) = running()
        defer { host.finish() }
        let strip = try strip(host)
        let texts = host.nativeViews(AppKitTextView.self)

        XCTAssertEqual(strip.frame.width, 400, accuracy: 1)
        XCTAssertEqual(strip.frame.height, AppKitBottomToolbar.height, accuracy: 0.5)
        XCTAssertEqual(texts.count, 2)
        let frames = texts.map { $0.convert($0.bounds, to: strip.superview) }
        XCTAssertTrue(frames.allSatisfy { !$0.intersects(strip.frame) }, "between its neighbors, over neither")
        let shown = strip.shownForTesting
        XCTAssertEqual(shown.leading.map(\.count), [1])
        XCTAssertEqual(shown.trailing.map(\.count), [1])
        XCTAssertEqual(shown.overflow.count, 1)
        XCTAssertNil(host.nativeViews(AppKitFootBar.self).first { $0.showsAnything }, "no page's foot shows them")
    }

    /// READ RIGHT TO LEFT ITS LEADING ACTION STANDS AT THE RIGHT, the reading's start, and the rest at the left.
    func testReadRightToLeftItsLeadingActionStandsAtTheRight() throws {
        let host = autoreleasepool { AppKitRuntime.running { RightToLeftPage() } }
        defer { host.finish() }
        let strip = try strip(host)
        let (leading, trailing) = (strip.runs[0].frame, strip.runs[1].frame)

        XCTAssertEqual(strip.frame.width, 400, accuracy: 1)
        XCTAssertGreaterThan(leading.midX, strip.bounds.midX, "the leading action at the right: \(leading)")
        XCTAssertLessThan(trailing.midX, strip.bounds.midX, "the rest at the left: \(trailing)")
    }

    /// WHAT CHANGES INSIDE IT SHOWS ITS STRIP AGAIN: an item's words; holding nothing it takes no room, and its
    /// items given back stand again.
    func testWhatChangesInsideItShowsItsStripAgain() throws {
        let (host, holds, words, _) = running()
        defer { host.finish() }
        let strip = try strip(host)
        func titles() -> [String] { AppKitRuntime.views(NSButton.self, in: strip).map(\.title).filter { !$0.isEmpty } }
        XCTAssertEqual(titles(), ["Bold", "Share"])

        words.wrappedValue = "Heavy"
        host.runtime.pump.turn()
        XCTAssertEqual(titles(), ["Heavy", "Share"], "an item's words")

        let below = try XCTUnwrap(host.nativeViews(AppKitTextView.self).last)
        let standing = below.convert(below.bounds, to: nil).maxY
        holds.wrappedValue = false
        host.runtime.pump.turn()
        strip.window?.contentView?.layoutSubtreeIfNeeded()
        XCTAssertFalse(strip.holdsItems)
        XCTAssertTrue(strip.isHidden, "holding nothing, it stands not shown")
        // The views beside it travel to their new places over the frames that follow: the words under it one
        // spacing from the words above it, as beside any view hidden.
        let above = try XCTUnwrap(host.nativeViews(AppKitTextView.self).first)
        let gap = { above.convert(above.bounds, to: nil).minY - below.convert(below.bounds, to: nil).maxY }
        // The frames run on the clock: the walk goes on while the animator moves, a moment a frame.
        var frames = 0
        while abs(gap() - 10) > 0.5, frames < 3 || host.animatingForTesting, frames < 3000 {
            host.displayFrameForTesting()
            strip.window?.contentView?.layoutSubtreeIfNeeded()
            usleep(2000)
            frames += 1
        }
        XCTAssertNotEqual(below.convert(below.bounds, to: nil).maxY, standing, "what stood under it closes up")
        XCTAssertEqual(gap(), 10, accuracy: 0.5, "no room and no spacing of its own")

        holds.wrappedValue = true
        host.runtime.pump.turn()
        strip.window?.contentView?.layoutSubtreeIfNeeded()
        XCTAssertEqual(strip.frame.height, AppKitBottomToolbar.height, accuracy: 0.5)
        XCTAssertEqual(titles(), ["Heavy", "Share"])
    }

    /// ITS ITEM CHOSEN RUNS, and it wears the ground it is given, painted.
    func testItsItemRunsAndItWearsItsLook() throws {
        let (host, _, _, heard) = running()
        defer { host.finish() }
        let strip = try strip(host)
        let bold = try XCTUnwrap(AppKitRuntime.views(NSButton.self, in: strip).first { $0.title == "Bold" })

        bold.performClick(nil)
        host.runtime.pump.turn()
        XCTAssertEqual(heard.values, ["bold"])
        XCTAssertEqual(strip.groundForTesting.color, nsColor(Color.navy.memberValue))
    }
}
#endif
