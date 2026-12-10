// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIUIKit
import XCTest

/// A setting's row: its words and a detail where a toggle's words stand, its switch or its box beside them.
private struct SettingPage: View {
    let kind: ToggleKind
    let on: State<Bool>
    let rightToLeft: Bool

    var body: some View {
        VStack {
            Toggle("Notifications", isOn: on.projectedValue).kind(kind).id("row").width(300).content {
                VStack {
                    Text("Notifications")
                    Text("Sound and badge")
                }
            }
        }
        .horizontalAlignment(.start)
        .layoutDirection(rightToLeft ? .rightToLeft : .leftToRight)
    }
}

/// A toggle holding content stands it where its words stand, its switch or its box beside, and takes a tap on it as
/// a tap on its words.
/// Design: docs/design/host/layout.md#a-toggles-content
@MainActor
final class UIKitToggleContentTests: XCTestCase {
    private func running(_ kind: ToggleKind, rightToLeft: Bool = false) -> (host: UIKitRuntime, on: State<Bool>) {
        let on = State(wrappedValue: false)
        let host = UIKitRuntime.running { SettingPage(kind: kind, on: on, rightToLeft: rightToLeft) }
        host.layOut()
        return (host, on)
    }

    /// Where `view`'s middle stands in `container`.
    private func middle(of view: UIView, in container: UIView) -> CGPoint {
        container.convert(CGPoint(x: view.bounds.midX, y: view.bounds.midY), from: view)
    }

    /// A SWITCH STANDS ITS CONTENT WHERE ITS WORDS STAND - from the start, the switch at the end, mirrored right to
    /// left - shows no words of its own and is named by them still; UIKit's hit test hands a tap on the content to
    /// its layout, whose tap turns the switch once.
    func testASwitchStandsItsContentWhereItsWordsStandAndTakesTheTap() throws {
        for rightToLeft in [false, true] {
            let (host, on) = running(.switch, rightToLeft: rightToLeft)
            defer { host.finish() }
            let row = try XCTUnwrap(host.views(UIKitSwitchView.self).first)
            let content = try XCTUnwrap(row.content?.layout)

            XCTAssertEqual(row.frame.width, 300, accuracy: 1)
            XCTAssertTrue(row.caption.isHidden, "no words of its own")
            XCTAssertEqual(row.control.accessibilityLabel, "Notifications")
            if rightToLeft {
                XCTAssertLessThanOrEqual(row.control.frame.maxX, content.frame.minX + 1, "the switch at the start")
            } else {
                XCTAssertLessThanOrEqual(content.frame.maxX, row.control.frame.minX + 1, "the switch at the end")
            }

            let words = try XCTUnwrap(host.views(UIKitTextView.self).first)
            let hit = row.hitTest(middle(of: words, in: row), with: nil)
            XCTAssertTrue(hit === content, "the hand on its content reaches its layout")
            let taps = content.gestureRecognizers?.compactMap { $0 as? UITapGestureRecognizer } ?? []
            XCTAssertEqual(taps.count, 1, "one tap on the content")
            row.tapWordsForTesting()
            host.runtime.pump.turn()
            XCTAssertTrue(on.wrappedValue, "turned once")
        }
    }

    /// A BOX STANDS ITS CONTENT AFTER IT, shows no words of its own, and takes a tap on the content as its own.
    func testABoxStandsItsContentAfterItAndTakesTheTap() throws {
        for rightToLeft in [false, true] {
            let (host, on) = running(.checkbox, rightToLeft: rightToLeft)
            defer { host.finish() }
            let box = try XCTUnwrap(host.views(UIKitCheckBoxView.self).first)
            let content = try XCTUnwrap(box.content?.layout)
            XCTAssertNil(box.configuration?.title, "no words of its own")
            if rightToLeft {
                XCTAssertLessThanOrEqual(content.frame.maxX, box.bounds.maxX - 10, "the content before the box")
            } else {
                XCTAssertGreaterThanOrEqual(content.frame.minX, 10, "the content after the box")
            }

            let words = try XCTUnwrap(host.views(UIKitTextView.self).first)
            XCTAssertTrue(box.hitTest(middle(of: words, in: box), with: nil) === box, "the hand on its content is the box's")
            box.sendActions(for: .primaryActionTriggered)
            host.runtime.pump.turn()
            XCTAssertTrue(on.wrappedValue, "turned once")
        }
    }

    /// A TOGGLE'S BUTTON STANDS ITS CONTENT AS ITS FACE, in place of its words, and takes the hand on it.
    func testAToggleButtonStandsItsContentAsItsFace() throws {
        let (host, _) = running(.button)
        defer { host.finish() }
        let button = try XCTUnwrap(host.views(UIKitToggleButtonView.self).first)
        let content = try XCTUnwrap(button.contentLayout)
        XCTAssertNil(button.configuration?.title)
        XCTAssertTrue(button.bounds.contains(content.frame), "inside the button")

        let words = try XCTUnwrap(host.views(UIKitTextView.self).first)
        XCTAssertTrue(button.hitTest(middle(of: words, in: button), with: nil) === button, "the hand on it is the button's")
    }
}
