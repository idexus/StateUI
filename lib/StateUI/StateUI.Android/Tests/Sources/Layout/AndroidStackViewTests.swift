// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAndroid
import XCTest

/// A row of two labels under a column whose direction a button turns.
struct TurningRow: View {
    @State private var rightToLeft = true

    var body: some View {
        VStack {
            HStack {
                Text("A").width(30).height(10)
                Text("B").width(10).height(10)
            }
            .spacing(4)
            .padding(horizontal: 6, vertical: 0)

            Button("Turn") { rightToLeft.toggle() }
        }
        .layoutDirection(rightToLeft ? .rightToLeft : .leftToRight)
    }
}

final class AndroidStackViewTests: XCTestCase {
    static var allTests: [(String, (AndroidStackViewTests) -> () throws -> Void)] {
        [
            ("testAStatedWidthIsMeasuredWithinItsRoom", testAStatedWidthIsMeasuredWithinItsRoom),
            ("testAStackPlacesItsChildrenWhereTheArithmeticSays", testAStackPlacesItsChildrenWhereTheArithmeticSays),
            ("testAStackWrapsItsChildrenWhereThePageCentersIt", testAStackWrapsItsChildrenWhereThePageCentersIt),
            ("testALayoutDoesNotCutItsChildrenOff", testALayoutDoesNotCutItsChildrenOff),
            ("testAButtonWhoseWordsGrowIsMeasuredWider", testAButtonWhoseWordsGrowIsMeasuredWider),
            ("testARowRightToLeftFillsFromTheRightAndFollowsItsParentsTurn", testARowRightToLeftFillsFromTheRightAndFollowsItsParentsTurn),
        ]
    }

    /// Points become pixels at the host's density - two here - and nothing else moves them.
    func testAStackPlacesItsChildrenWhereTheArithmeticSays() {
        onMainActor {
            let host = AndroidRuntime.running {
                VStack {
                    Text("A").width(100).height(40).alignment(horizontal: .start)
                    Text("B").width(80).height(60).alignment(horizontal: .end)
                }
                .spacing(10)
                .padding(20)
            }

            host.layOut(width: 1080, height: 1920)

            let labels = host.views(AndroidTextView.self)
            XCTAssertEqual(labels.count, 2)
            XCTAssertTrue(labels[0].frame == (40, 40, 200, 80), "\(labels[0].frame)")
            XCTAssertTrue(labels[1].frame == (1080 - 40 - 160, 140, 160, 120), "\(labels[1].frame)")
        }
    }

    func testAStackWrapsItsChildrenWhereThePageCentersIt() throws {
        try onMainActor {
            let host = AndroidRuntime.running {
                VStack {
                    Text("A").width(100).height(40)
                }
                .alignment(vertical: .center)
            }

            host.layOut(width: 1080, height: 1920)

            let stack = try XCTUnwrap(host.views(AndroidStackView.self).first)
            XCTAssertTrue(stack.frame == (0, (1920 - 80) / 2, 1080, 80), "\(stack.frame)")
        }
    }

    /// A stated width wider than the room its layout gives is measured within that room, as the host layer's rule
    /// says: its words wrap to the width it stands at, so it is as tall as the same words stated that width.
    func testAStatedWidthIsMeasuredWithinItsRoom() {
        onMainActor {
            let words = "Words enough to wrap onto more than one line at either of these widths, and some more."
            let host = AndroidRuntime.running {
                VStack {
                    VStack { Text(words).width(400) }.width(200)
                    VStack { Text(words).width(200) }.width(200)
                }
                .alignment(horizontal: .start, vertical: .top)
            }
            host.layOut(width: 1080, height: 1920)

            let texts = host.views(AndroidTextView.self)
            XCTAssertEqual(texts.count, 2)
            XCTAssertEqual(texts[0].frame.width, texts[1].frame.width, "placed within its room")
            XCTAssertEqual(texts[0].frame.height, texts[1].frame.height, "measured at a width it does not stand at")
        }
    }

    /// A child on its way, turned or moved, is drawn past its layout's edges: a layout cuts off only where told to.
    func testALayoutDoesNotCutItsChildrenOff() throws {
        try onMainActor {
            let host = AndroidRuntime.running { VStack { Text("moving").translationX(500) } }
            let stack = try XCTUnwrap(host.views(AndroidStackView.self).first)

            XCTAssertFalse(Java.callBool(stack.reference, TestJava.getClipChildren))
            XCTAssertFalse(Java.callBool(stack.reference, TestJava.getClipToPadding))
        }
    }

    /// The words a click writes are measured anew: the stack gives the button the room they take.
    func testAButtonWhoseWordsGrowIsMeasuredWider() throws {
        try onMainActor {
            let count = State(wrappedValue: 0)
            let host = AndroidRuntime.running(reducesMotion: true) {
                VStack {
                    Button(count.wrappedValue == 0 ? "Go" : "Gone a long way") { count.wrappedValue += 1 }
                        .alignment(horizontal: .center)
                }
            }
            host.layOut()
            let button = try XCTUnwrap(host.views(AndroidButtonView.self).first)
            let before = button.frame.width

            button.click()
            host.layOut()

            XCTAssertGreaterThan(button.frame.width, before + 100, "\(before) -> \(button.frame.width)")
        }
    }

    /// A row whose direction is right to left fills from the right; the direction is its parent's, and the
    /// parent turning lays the row out again - under less motion, so its places are read where they arrive rather
    /// than on the way a turn carries them.
    func testARowRightToLeftFillsFromTheRightAndFollowsItsParentsTurn() throws {
        try onMainActor {
            let host = AndroidRuntime.running(reducesMotion: true) { TurningRow() }
            host.layOut(width: 1080, height: 1920)
            let labels = host.views(AndroidTextView.self)
            XCTAssertEqual(labels.map { $0.frame.x }, [1080 - 12 - 60, 1080 - 80 - 20], "\(labels.map(\.frame))")

            try XCTUnwrap(host.views(AndroidButtonView.self).first).click()
            host.layOut(width: 1080, height: 1920)

            XCTAssertEqual(host.views(AndroidTextView.self).map { $0.frame.x }, [12, 80])
        }
    }
}
