// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAndroid
import XCTest

/// Words nobody chooses on a bar as Android holds them: on the bar a label of their own, behind its overflow an entry
/// nobody can choose - also where Android moves them there for want of room.
final class AndroidBarLabelTests: XCTestCase {
    static var allTests: [(String, (AndroidBarLabelTests) -> () throws -> Void)] {
        [
            ("testWordsTheBarHasNoRoomForAreChosenByNobody", testWordsTheBarHasNoRoomForAreChosenByNobody),
        ]
    }

    /// WORDS THE BAR HAS NO ROOM FOR ARE CHOSEN BY NOBODY: more words than any bar holds, declared on it - those
    /// Android moves behind the overflow for want of room are entries nobody can choose there, and those standing on
    /// the bar draw their picture whole.
    func testWordsTheBarHasNoRoomForAreChosenByNobody() throws {
        try onMainActor {
            let host = AndroidRuntime.running {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    Text("Root")
                        .toolbar {
                            Label("First words", icon: .platform(.share))
                            Text("Second words")
                            Text("Third words")
                            Text("Fourth words")
                            Text("Fifth words")
                            Text("Sixth words")
                            Text("Seventh words")
                        }
                } destination: { _ in Text("Pushed") }
            }
            host.layOut()
            let bar = try XCTUnwrap(host.views(AndroidNavigationStackView.self).first?.bar)
            let entries = AndroidDriver.laidOut(bar)
            XCTAssertEqual(entries.count, 7, "every label read")

            let behind = entries.filter { !$0.onBar }
            XCTAssertFalse(behind.isEmpty, "some words found no room on the bar")
            XCTAssertEqual(behind.filter(\.enabled).map(\.id), [], "nobody can choose them there")
            XCTAssertTrue(entries.contains { $0.onBar && $0.enabled }, "the bar shows its words as words")
            XCTAssertFalse(Java.callStaticBool(AndroidDriver.testMenus, AndroidDriver.dimsAPicture, .object(bar.reference)),
                           "a picture on the bar drawn whole")
        }
    }
}
