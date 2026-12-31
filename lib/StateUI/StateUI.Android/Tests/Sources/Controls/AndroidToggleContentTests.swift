// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIAndroid
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAndroid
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
            .width(300)
            .isEnabled(enabled)
        }
        .alignment(horizontal: .start)
        .layoutDirection(rightToLeft ? .rightToLeft : .leftToRight)
    }
}

/// A toggle holding content stands it over the room its control keeps for its words, and a touch on it reaches the
/// control under it.
/// Design: docs/design/platforms/android/controls.md#a-controls-content
final class AndroidToggleContentTests: XCTestCase {
    static var allTests: [(String, (AndroidToggleContentTests) -> () throws -> Void)] {
        [
            ("testTheContentStandsInTheRoomTheToggleKeepsForItsWords", testTheContentStandsInTheRoomTheToggleKeepsForItsWords),
            ("testATouchOnTheContentTurnsItOnce", testATouchOnTheContentTurnsItOnce),
            ("testATouchOnADisabledTogglesContentTurnsNothing", testATouchOnADisabledTogglesContentTurnsNothing),
            ("testAToggleButtonStandsItsContentAsItsFace", testAToggleButtonStandsItsContentAsItsFace),
        ]
    }

    @MainActor
    private static func running(
        _ kind: ToggleKind, rightToLeft: Bool = false, enabled: Bool = true
    ) -> (host: AndroidRuntime, on: State<Bool>) {
        let on = State(wrappedValue: false)
        let host = AndroidRuntime.running(reducesMotion: true) {
            SettingPage(kind: kind, on: on, rightToLeft: rightToLeft, enabled: enabled)
        }
        host.layOut()
        return (host, on)
    }

    /// THE CONTENT STANDS IN THE ROOM THE TOGGLE KEEPS FOR ITS WORDS - a switch's before its thumb, a box's after its
    /// box, mirrored right to left - the control the whole of its holder, writing no words of its own.
    func testTheContentStandsInTheRoomTheToggleKeepsForItsWords() throws {
        try onMainActor {
            for kind in [ToggleKind.switch, .checkbox] {
                for rightToLeft in [false, true] {
                    let (host, _) = Self.running(kind, rightToLeft: rightToLeft)
                    let toggle = try XCTUnwrap(host.views(AndroidToggleView.self).first)
                    let holder = try XCTUnwrap(toggle.contentHolder, "\(kind)")
                    let content = try XCTUnwrap(host.views(AndroidStackView.self).last)
                    let (left, right) = (
                        Java.callInt(toggle.reference, JavaAPI.getCompoundPaddingLeft),
                        Java.callInt(toggle.reference, JavaAPI.getCompoundPaddingRight))

                    XCTAssertEqual(Java.callInt(toggle.reference, TestJava.getWidth), holder.frame.width, "\(kind): the whole of it")
                    XCTAssertEqual(Java.callInt(toggle.reference, TestJava.getTextLength), 0, "\(kind): no words of its own")
                    XCTAssertGreaterThanOrEqual(content.frame.x, left - 1, "\(kind) \(rightToLeft): clear of its start")
                    XCTAssertLessThanOrEqual(
                        content.frame.x + content.frame.width, holder.frame.width - right + 1, "\(kind) \(rightToLeft): clear of its end")
                    let markAtLeft = (kind == .checkbox) != rightToLeft
                    XCTAssertGreaterThan(markAtLeft ? left : right, 2 * max(markAtLeft ? right : left, 1),
                                         "\(kind) \(rightToLeft): its mark on the side it stands")
                }
            }
        }
    }

    /// A TOUCH ON THE CONTENT IS THE TOGGLE'S: a finger down on the content reaches the control under it - Android
    /// stands it pressed - and its click turns it once. (A view in no window runs no click Android posts, so the
    /// click is the control's own, as a button's test clicks it.)
    func testATouchOnTheContentTurnsItOnce() throws {
        try onMainActor {
            for kind in [ToggleKind.switch, .checkbox, .button] {
                let (host, on) = Self.running(kind)
                let toggle = try XCTUnwrap(host.views(AndroidToggleView.self).first)
                let holder = try XCTUnwrap(toggle.contentHolder)
                let content = try XCTUnwrap(host.views(AndroidStackView.self).last)
                let (x, y) = (
                    Float(content.frame.x + content.frame.width / 2), Float(content.frame.y + content.frame.height / 2))

                holder.touch(0, x: x, y: y)
                XCTAssertTrue(Java.callBool(toggle.reference, TestJava.isPressed), "\(kind): the finger on the content presses it")
                holder.touch(1, x: x, y: y, at: 50)
                toggle.turnAsTheUser()
                host.runtime.pump.turn()
                XCTAssertTrue(on.wrappedValue, "\(kind): turned")
                XCTAssertTrue(toggle.isOn, "\(kind): once")
            }
        }
    }

    /// A TOUCH ON A DISABLED TOGGLE'S CONTENT TURNS NOTHING: the finger reaches the control under it, which a
    /// disabled control does not stand pressed, and nothing turns once it lifts.
    func testATouchOnADisabledTogglesContentTurnsNothing() throws {
        try onMainActor {
            for kind in [ToggleKind.switch, .checkbox, .button] {
                let (host, on) = Self.running(kind, enabled: false)
                let toggle = try XCTUnwrap(host.views(AndroidToggleView.self).first)
                let holder = try XCTUnwrap(toggle.contentHolder)
                let content = try XCTUnwrap(host.views(AndroidStackView.self).last)
                let (x, y) = (
                    Float(content.frame.x + content.frame.width / 2), Float(content.frame.y + content.frame.height / 2))

                holder.touch(0, x: x, y: y)
                XCTAssertFalse(Java.callBool(toggle.reference, TestJava.isPressed), "\(kind): a disabled toggle is not pressed")
                holder.touch(1, x: x, y: y, at: 50)
                host.runtime.pump.turn()
                XCTAssertFalse(on.wrappedValue, "\(kind): turned not")
                XCTAssertFalse(toggle.isOn, "\(kind)")
            }
        }
    }

    /// A TOGGLE'S BUTTON STANDS ITS CONTENT AS ITS FACE, inside its padding, writing no words of its own.
    func testAToggleButtonStandsItsContentAsItsFace() throws {
        try onMainActor {
            let (host, _) = Self.running(.button)
            let toggle = try XCTUnwrap(host.views(AndroidToggleView.self).first)
            let holder = try XCTUnwrap(toggle.contentHolder)
            let content = try XCTUnwrap(host.views(AndroidStackView.self).last)

            XCTAssertEqual(Java.callInt(toggle.reference, TestJava.getTextLength), 0)
            XCTAssertEqual(content.frame.x, Java.callInt(toggle.reference, JavaAPI.getPaddingLeft), accuracy: 1)
            XCTAssertLessThanOrEqual(content.frame.x + content.frame.width, holder.frame.width)
        }
    }
}
