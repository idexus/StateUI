// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAndroid
import XCTest

final class AndroidScrollSupersededTests: XCTestCase {
    static var allTests: [(String, (AndroidScrollSupersededTests) -> () throws -> Void)] {
        [("testNewPaddingDoesNotCancelAPendingFarJump", testNewPaddingDoesNotCancelAPendingFarJump),
            ("testAPendingJumpFollowsItsRecordThroughASort", testAPendingJumpFollowsItsRecordThroughASort),
            ("testAVisibleTargetSupersedesAPendingFarJump", testAVisibleTargetSupersedesAPendingFarJump)]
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

    func testNewPaddingDoesNotCancelAPendingFarJump() throws {
        try onMainActor {
            let handle = Control<ItemsView<Int>>()
            let answer = State(wrappedValue: "waiting")
            let driver = AndroidDriver()
            _ = driver.start(clock: nil, reducesMotion: true) {
                VStack {
                    Text("Messages")
                    ItemsView(0..<300) { Text("Row \($0)").height(48) }
                        .control(handle).width(300).height(240)
                }
            }
            defer { driver.close() }
            let host = try XCTUnwrap(driver.runtime)
            let list = try XCTUnwrap(host.views(AndroidItemsView.self).first)
            let ids = try XCTUnwrap(list.holders.entries.sections.first?.items)
            for _ in 0..<100 {
                if list.cellForTesting(ids[0])?.shown != nil { break }
                driver.step()
            }
            XCTAssertNotNil(list.cellForTesting(ids[0])?.shown)

            let task = Task.immediate { @MainActor in
                do {
                    try await handle.scroll(to: 250, alignment: .start)
                    answer.wrappedValue = "returned"
                } catch {
                    answer.wrappedValue = "threw \(error)"
                }
            }
            defer { task.cancel() }
            driver.turn()
            XCTAssertEqual(list.holders.scrollTarget?.identity, ids[250])

            list.applyClearance(
                Clearance(top: 40, left: 0, bottom: 0, right: 0))
            for _ in 0..<100 {
                if answer.wrappedValue != "waiting" { break }
                driver.step()
            }

            XCTAssertEqual(answer.wrappedValue, "returned",
                           "the padding must not replace the pending jump")
            XCTAssertNotNil(list.cellForTesting(ids[250])?.shown)
            XCTAssertNil(list.holders.scrollTarget)
        }
    }

    /// A scroll to an item far off follows the item as a sort moves it before the list is laid out: it arrives where the item
    /// stands now, and answers.
    func testAPendingJumpFollowsItsRecordThroughASort() throws {
        try onMainActor {
            let rows = State(wrappedValue: Array(0..<300))
            let driver = AndroidDriver()
            _ = driver.start(clock: nil, reducesMotion: true) {
                VStack {
                    ItemsView(rows.wrappedValue) { Text("Row \($0)").height(48) }
                        .width(300).height(240)
                }
            }
            defer { driver.close() }
            let host = try XCTUnwrap(driver.runtime)
            let list = try XCTUnwrap(host.views(AndroidItemsView.self).first)
            let ids = try XCTUnwrap(list.holders.entries.sections.first?.items)
            for _ in 0..<100 {
                if list.cellForTesting(ids[0])?.shown != nil { break }
                driver.step()
            }

            list.scroll(to: ids[250], alignment: .start, answering: nil)
            XCTAssertEqual(list.holders.scrollTarget?.identity, ids[250])
            rows.wrappedValue.swapAt(90, 250)
            driver.turn()
            XCTAssertEqual(list.holders.identities[90], ids[250])

            for _ in 0..<100 {
                if list.holders.scrollTarget == nil { break }
                driver.step()
            }
            XCTAssertNil(list.holders.scrollTarget, "the jump waited at the old index")
            XCTAssertNotNil(list.cellForTesting(ids[250])?.shown)
        }
    }
}
