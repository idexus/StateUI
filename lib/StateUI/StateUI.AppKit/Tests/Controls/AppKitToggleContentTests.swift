// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
import XCTest

/// A setting's row: its words and a detail where a toggle's words stand, its switch or its box beside them.
private struct SettingPage: View {
    let kind: ToggleKind
    let on: State<Bool>
    let rightToLeft: Bool
    var enabled = true

    var body: some View {
        VStack {
            Toggle("Notifications", isOn: on.projectedValue) {
                VStack {
                    Text("Notifications")
                    Text("Sound and badge")
                }
            }
            .kind(kind)
            .id("row")
            .width(300)
            .isEnabled(enabled)
        }
        .alignment(horizontal: .start)
        .layoutDirection(rightToLeft ? .rightToLeft : .leftToRight)
    }
}

/// A toggle holding content stands it where its words stand, its switch or its box beside, and takes a click on it
/// as a click on its words.
/// Design: docs/design/host/layout.md#a-toggles-content
@MainActor
final class AppKitToggleContentTests: XCTestCase {
    private func running(
        _ kind: ToggleKind, rightToLeft: Bool = false, enabled: Bool = true
    ) -> (host: AppKitRuntime, on: State<Bool>) {
        let on = State(wrappedValue: false)
        let host = autoreleasepool {
            AppKitRuntime.running { SettingPage(kind: kind, on: on, rightToLeft: rightToLeft, enabled: enabled) }
        }
        for controller in host.windowsForTesting { controller.window?.contentView?.layoutSubtreeIfNeeded() }
        return (host, on)
    }

    /// A SWITCH STANDS ITS CONTENT WHERE ITS WORDS STAND - from the start, the switch at the end, mirrored right to
    /// left - shows no words of its own, and is named by them still.
    func testASwitchStandsItsContentWhereItsWordsStand() throws {
        for rightToLeft in [false, true] {
            let (host, _) = running(.switch, rightToLeft: rightToLeft)
            defer { host.finish() }
            let row = try XCTUnwrap(host.nativeViews(AppKitSwitchView.self).first)
            let content = try XCTUnwrap(row.content?.layout)

            XCTAssertEqual(row.frame.width, 300, accuracy: 1)
            XCTAssertTrue(row.caption.isHidden, "no words of its own")
            XCTAssertEqual(row.control.accessibilityLabel(), "Notifications")
            XCTAssertGreaterThan(content.frame.width, 200)
            if rightToLeft {
                XCTAssertLessThanOrEqual(row.control.frame.maxX, content.frame.minX + 1, "the switch at the start")
            } else {
                XCTAssertLessThanOrEqual(content.frame.maxX, row.control.frame.minX + 1, "the switch at the end")
            }
        }
    }

    /// A CLICK ON A SWITCH'S CONTENT TURNS IT ONCE, as a click on its words does: AppKit's hit test hands the click to
    /// the layout the content stands in, whose click recognizer turns the switch.
    func testAClickOnASwitchsContentTurnsItOnce() throws {
        let (host, on) = running(.switch)
        defer { host.finish() }
        let row = try XCTUnwrap(host.nativeViews(AppKitSwitchView.self).first)
        let content = try XCTUnwrap(row.content?.layout)
        let words = try XCTUnwrap(host.nativeViews(AppKitTextView.self).first)
        let middle = words.convert(NSPoint(x: words.bounds.midX, y: words.bounds.midY), to: row.superview)
        XCTAssertTrue(row.hitTest(middle) === content, "the hand on its content reaches the switch's row")

        let clicks = content.gestureRecognizers.compactMap { $0 as? NSClickGestureRecognizer }
        XCTAssertEqual(clicks.count, 1, "one click recognizer on the content")
        for click in clicks { _ = (click.target as AnyObject?)?.perform(click.action) }
        for _ in 0..<5 { host.runtime.pump.turn() }
        XCTAssertEqual(row.control.state, .on)
        XCTAssertTrue(on.wrappedValue, "turned once")
    }

    /// A DISABLED SWITCH'S CONTENT TURNS NOTHING: the click its content's recognizer hears asks the switch, which
    /// refuses it as it refuses a click on its words.
    func testADisabledSwitchsContentTurnsNothing() throws {
        let (host, on) = running(.switch, enabled: false)
        defer { host.finish() }
        let row = try XCTUnwrap(host.nativeViews(AppKitSwitchView.self).first)
        let content = try XCTUnwrap(row.content?.layout)
        XCTAssertFalse(row.control.isEnabled)

        for click in content.gestureRecognizers.compactMap({ $0 as? NSClickGestureRecognizer }) {
            _ = (click.target as AnyObject?)?.perform(click.action)
        }
        for _ in 0..<5 { host.runtime.pump.turn() }
        XCTAssertEqual(row.control.state, .off)
        XCTAssertFalse(on.wrappedValue, "a disabled switch turns not")
    }

    /// A DISABLED BOX'S OR BUTTON'S CONTENT TURNS NOTHING: the hand on it is the control's, which takes no click.
    func testADisabledBoxsOrButtonsContentTurnsNothing() throws {
        for kind in [ToggleKind.checkbox, .button] {
            let (host, on) = running(kind, enabled: false)
            defer { host.finish() }
            let control: NSButton = try kind == .checkbox
                ? XCTUnwrap(host.nativeViews(AppKitCheckBoxView.self).first)
                : XCTUnwrap(host.nativeViews(AppKitToggleButtonView.self).first)
            let words = try XCTUnwrap(host.nativeViews(AppKitTextView.self).first)
            let middle = words.convert(NSPoint(x: words.bounds.midX, y: words.bounds.midY), to: control.superview)
            XCTAssertTrue(control.hitTest(middle) === control, "\(kind): the hand on its content is the control's")
            XCTAssertFalse(control.isEnabled, "\(kind)")
            control.performClick(nil)
            for _ in 0..<5 { host.runtime.pump.turn() }
            XCTAssertFalse(on.wrappedValue, "\(kind): a disabled toggle turns not")
        }
    }

    /// A BOX STANDS ITS CONTENT AFTER IT, shows no words of its own, and takes a click on the content as its own.
    func testABoxStandsItsContentAfterItAndTakesTheClick() throws {
        for rightToLeft in [false, true] {
            let (host, on) = running(.checkbox, rightToLeft: rightToLeft)
            defer { host.finish() }
            let box = try XCTUnwrap(host.nativeViews(AppKitCheckBoxView.self).first)
            let content = try XCTUnwrap(box.content?.layout)
            XCTAssertEqual(box.title, "", "no words of its own")
            if rightToLeft {
                XCTAssertLessThanOrEqual(content.frame.maxX, box.bounds.maxX - 10, "the content before the box")
            } else {
                XCTAssertGreaterThanOrEqual(content.frame.minX, 10, "the content after the box")
            }

            let words = try XCTUnwrap(host.nativeViews(AppKitTextView.self).first)
            let middle = words.convert(NSPoint(x: words.bounds.midX, y: words.bounds.midY), to: box.superview)
            XCTAssertTrue(box.hitTest(middle) === box, "the hand on its content is the box's")
            box.performClick(nil)
            for _ in 0..<5 { host.runtime.pump.turn() }
            XCTAssertTrue(on.wrappedValue, "turned once")
        }
    }

    /// A TOGGLE'S BUTTON STANDS ITS CONTENT AS ITS FACE, in place of its words, and takes the hand on it.
    func testAToggleButtonStandsItsContentAsItsFace() throws {
        let (host, on) = running(.button)
        defer { host.finish() }
        let button = try XCTUnwrap(host.nativeViews(AppKitToggleButtonView.self).first)
        let content = try XCTUnwrap(button.contentLayout)
        XCTAssertEqual(button.title, "")
        XCTAssertTrue(button.bounds.contains(content.frame), "inside the button")

        let words = try XCTUnwrap(host.nativeViews(AppKitTextView.self).first)
        let middle = words.convert(NSPoint(x: words.bounds.midX, y: words.bounds.midY), to: button.superview)
        XCTAssertTrue(button.hitTest(middle) === button, "the hand on its content is the button's")
        button.performClick(nil)
        for _ in 0..<5 { host.runtime.pump.turn() }
        XCTAssertTrue(on.wrappedValue, "turned once")
    }
}
#endif
