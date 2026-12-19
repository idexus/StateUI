// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAndroid
import XCTest

final class AndroidScrollSupersededTests: XCTestCase {
    static var allTests: [(String, (AndroidScrollSupersededTests) -> () throws -> Void)] {
        [("testAVisibleTargetSupersedesAPendingFarJump", testAVisibleTargetSupersedesAPendingFarJump)]
    }

    func testAVisibleTargetSupersedesAPendingFarJump() throws {
        try onMainActor {
            let driver = AndroidDriver()
            _ = driver.start(clock: nil, reducesMotion: true) {
                ItemsView(0..<300) { Text("Row \($0)").height(48) }.width(300).height(240)
            }
            defer { driver.close() }
            let host = try XCTUnwrap(driver.runtime)
            let list = try XCTUnwrap(host.views(AndroidItemsView.self).first)
            let ids = try XCTUnwrap(list.holders.entries.sections.first?.items)
            guard ids.count == 300 else { return XCTFail("Missing rows") }
            for _ in 0..<100 {
                guard list.cellForTesting(ids[0])?.shown == nil || list.standing.reach.y <= 0 else { break }
                driver.step()
            }
            XCTAssertNotNil(list.cellForTesting(ids[0])?.shown)
            XCTAssertGreaterThan(list.standing.reach.y, 0)
            list.scroll(to: ids[250], alignment: .start, answering: nil)
            list.scroll(to: ids[0], alignment: .nearest, answering: nil)
            driver.step()
            for _ in 0..<100 {
                guard list.holders.scrollTarget != nil else { break }
                driver.step()
            }
            XCTAssertNil(list.holders.scrollTarget, "The newer scroll must finish")
            XCTAssertEqual(list.standing.offset.y, 0, accuracy: 1, "The cancelled jump must not move the list")
            XCTAssertNotNil(list.cellForTesting(ids[0])?.shown)
        }
    }
}
