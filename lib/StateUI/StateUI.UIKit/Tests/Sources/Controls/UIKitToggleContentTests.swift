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

/// A toggle holding content stands it where its words stand, its switch or its box beside, and takes a tap on it as
/// a tap on its words.
/// Design: docs/design/host/layout.md#a-toggles-content
@MainActor
final class UIKitToggleContentTests: XCTestCase {
    private func running(
        _ kind: ToggleKind, rightToLeft: Bool = false, enabled: Bool = true
    ) -> (host: UIKitRuntime, on: State<Bool>) {
        let on = State(wrappedValue: false)
        let host = UIKitRuntime.running { SettingPage(kind: kind, on: on, rightToLeft: rightToLeft, enabled: enabled) }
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

    /// A DISABLED SWITCH'S CONTENT TURNS NOTHING: the tap its content's layout hears asks the switch, which refuses it
    /// as it refuses a tap on its words.
    func testADisabledSwitchsContentTurnsNothing() throws {
        let (host, on) = running(.switch, enabled: false)
        defer { host.finish() }
        let row = try XCTUnwrap(host.views(UIKitSwitchView.self).first)
        XCTAssertFalse(row.control.isEnabled)
        row.tapWordsForTesting()
        host.runtime.pump.turn()
        XCTAssertFalse(row.control.isOn)
        XCTAssertFalse(on.wrappedValue, "a disabled switch turns not")
    }

    /// A DISABLED BOX'S OR BUTTON'S CONTENT TURNS NOTHING: UIKit's hit test passes through a disabled control, its
    /// content included, so the hand on it reaches nothing of it.
    func testTheHandPassesThroughADisabledBoxsOrButtonsContent() throws {
        for kind in [ToggleKind.checkbox, .button] {
            let (host, _) = running(kind, enabled: false)
            defer { host.finish() }
            let control: UIControl = try kind == .checkbox
                ? XCTUnwrap(host.views(UIKitCheckBoxView.self).first)
                : XCTUnwrap(host.views(UIKitToggleButtonView.self).first)
            let words = try XCTUnwrap(host.views(UIKitTextView.self).first)
            XCTAssertFalse(control.isEnabled, "\(kind)")
            let hit = control.hitTest(middle(of: words, in: control), with: nil)
            XCTAssertTrue(hit.map { !$0.isDescendant(of: control) } ?? true,
                          "\(kind): the hand on its content reaches nothing of it, but \(String(describing: hit))")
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

    /// A toggle's own name for a screen reader is the author's: turning it, which shows its other picture, names it no other.
    func testTurningKeepsTheNameItsAuthorGave() throws {
        let locked = State(wrappedValue: false)
        let host = UIKitRuntime.running {
            VStack {
                Toggle(isOn: locked.projectedValue) { Label("Lock", icon: locked.wrappedValue ? .lock : .unlock) }
                    .kind(.button).shows(.iconOnly).accessibilityLabel("Lock this document")
                Toggle(isOn: false) { Label("Mute", icon: .heart) }.kind(.button).shows(.iconOnly)
            }
        }
        defer { host.finish() }
        let buttons = host.views(UIKitToggleButtonView.self)
        XCTAssertEqual(buttons.map(\.accessibilityLabel), ["Lock this document", "Mute"])
        for button in buttons { button.turnAsTheUser() }
        host.runtime.pump.turn()
        XCTAssertEqual(buttons.map(\.accessibilityLabel), ["Lock this document", "Mute"], "turned")
    }

    /// Words with no picture stand where they stood, in the same room, whatever is said of the picture's place meanwhile -
    /// read either way.
    func testALabelWithNoPictureKeepsItsWordsWhereTheyStand() throws {
        for direction in [LayoutDirection.leftToRight, .rightToLeft] {
            let (side, square, gap) = (
                State(wrappedValue: IconSide.start), State(wrappedValue: 20.0), State(wrappedValue: 4.0))
            let host = UIKitRuntime.running(reducesMotion: true) {
                VStack {
                    Label("Other", icon: nil).iconSide(side.projectedValue).iconSize(square.projectedValue)
                        .iconSpacing(gap.projectedValue).width(240)
                }.layoutDirection(direction)
            }
            defer { host.finish() }
            host.layOut()
            let words = try XCTUnwrap(host.views(UIKitTextView.self).first)
            let stood = words.convert(words.bounds, to: nil)
            for value in IconSide.allCases {
                side.wrappedValue = value
                square.wrappedValue += 12
                gap.wrappedValue += 6
                host.runtime.pump.turn()
                host.layOut()
                XCTAssertEqual(words.convert(words.bounds, to: nil), stood, "\(direction) \(value)")
            }
        }
    }

    /// A toggle of two pictures of different widths stands in its row in the room of the one it shows, turned or not.
    func testTurningARowMeasuresItsOtherPicture() throws {
        let on = State(wrappedValue: false)
        let host = UIKitRuntime.running(reducesMotion: true) {
            HStack {
                Toggle(isOn: on.projectedValue) {
                    Label("Play", icon: on.wrappedValue ? "test_wide.png" : "test_dot.png")
                }
                .kind(.button)
                Text("Next")
            }
        }
        defer { host.finish() }
        host.layOut()
        let button = try XCTUnwrap(host.views(UIKitToggleButtonView.self).first)
        let row = try XCTUnwrap(host.views(UIKitStackView.self).first {
            $0.items.first?.view === button
        })
        let before = row.measuredSize(width: nil)

        on.wrappedValue = true
        host.runtime.pump.turn()
        host.layOut()

        XCTAssertTrue(button.isOn)
        let actual = row.contentSize(width: nil)
        XCTAssertGreaterThan(actual.width, before.width,
                             "the second picture must need more room")
        XCTAssertEqual(row.measuredSize(width: nil), actual,
                       "the row kept the first picture's measurement")
    }
}
