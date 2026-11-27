// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// A scroller says where it went once a frame and rests once a movement: at
/// the end of a hold that ran its throw out, or once it has stood still.
@MainActor
final class UserScrollTests: XCTestCase {
    @MainActor
    func testTheMovesOfAFrameAreOneMoveAndAQuietMovementRestsOnce() {
        let userScroll = UserScroll()

        userScroll.userMoved(from: Point(x: 0, y: 0), to: Point(x: 0, y: 10))
        userScroll.userMoved(from: Point(x: 0, y: 10), to: Point(x: 0, y: 25))
        XCTAssertEqual(userScroll.frame(now: 0), [.moved(from: Point(x: 0, y: 0), to: Point(x: 0, y: 25))])

        XCTAssertEqual(userScroll.frame(now: 100), [])
        XCTAssertTrue(userScroll.wantsFrames, "still counting the quiet")
        XCTAssertEqual(userScroll.frame(now: 120), [.rested])
        XCTAssertEqual(userScroll.frame(now: 300), [], "said once")
        XCTAssertFalse(userScroll.wantsFrames)
    }

    /// A finger that holds still keeps the movement going; let go, what it threw rests once it stands still.
    @MainActor
    func testAHeldScrollerRestsOnlyAfterItIsLetGo() {
        let userScroll = UserScroll()

        userScroll.holdBegan()
        userScroll.userMoved(from: Point(x: 0, y: 0), to: Point(x: 0, y: 40))
        _ = userScroll.frame(now: 0)
        XCTAssertEqual(userScroll.frame(now: 500), [], "held, it does not rest however still it stands")

        userScroll.holdEnded(rests: false)
        userScroll.userMoved(from: Point(x: 0, y: 40), to: Point(x: 0, y: 90))
        XCTAssertEqual(userScroll.frame(now: 520), [.moved(from: Point(x: 0, y: 40), to: Point(x: 0, y: 90))])
        XCTAssertEqual(userScroll.frame(now: 600), [])
        XCTAssertEqual(userScroll.frame(now: 640), [.rested])
    }

    /// A finger that catches a throw carries its movement on: one rest when it is over, none lost.
    @MainActor
    func testAHoldThatCatchesAThrowRestsOnce() {
        let userScroll = UserScroll()

        userScroll.userMoved(from: Point(x: 0, y: 0), to: Point(x: 0, y: 30))
        _ = userScroll.frame(now: 0)
        userScroll.holdBegan()
        XCTAssertEqual(userScroll.frame(now: 200), [], "caught, still held")

        userScroll.holdEnded(rests: true)
        XCTAssertEqual(userScroll.frame(now: 216), [.rested])
    }

    /// A hold that moved nothing says nothing when it ends.
    @MainActor
    func testAHoldThatMovedNothingSaysNothing() {
        let userScroll = UserScroll()

        userScroll.holdBegan()
        userScroll.holdEnded(rests: true)
        XCTAssertEqual(userScroll.frame(now: 0), [])
        XCTAssertFalse(userScroll.wantsFrames)
    }
}
