// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAndroid
import StateUIConformance
import XCTest

/// Three layers told apart by their widths: red 10, blue 20, green 30. A button raises blue by a described
/// `zIndex`, another green by a bound one.
struct LayeredBoxes: View {
    @State private var blueInFront = false
    @State private var green = 0

    var body: some View {
        VStack {
            ZStack {
                Rectangle()
                    .fill(.red)
                    .width(10)
                    .zIndex(blueInFront ? 0 : 1)
                Rectangle()
                    .fill(.blue)
                    .width(20)
                    .zIndex(blueInFront ? 1 : 0)
                Rectangle()
                    .fill(.green)
                    .width(30)
                    .zIndex($green)
            }
            .height(40)

            Button("Blue").onClicked { blueInFront = true }
            Button("Green").onClicked { green = 5 }
        }
    }
}

final class AndroidZStackViewTests: XCTestCase {
    static var allTests: [(String, (AndroidZStackViewTests) -> () throws -> Void)] {
        [
            ("testAZStackStandsEachChildInItsArea", testAZStackStandsEachChildInItsArea),
            ("testAPlacementRunStandsAndDrawsEachChildAsItSays", testAPlacementRunStandsAndDrawsEachChildAsItSays),
            ("testAZStackHoldsItsChildrenInTheDrawingOrder", testAZStackHoldsItsChildrenInTheDrawingOrder),
            ("testAZStacksPaddingNarrowsItsRoom", testAZStacksPaddingNarrowsItsRoom),
            ("testALayoutPaintsItsBoxAndCutsWhatItHoldsWhereItClips", testALayoutPaintsItsBoxAndCutsWhatItHoldsWhereItClips),
            ("testALayoutWithAPlainColorKeepsAPlainBackground", testALayoutWithAPlainColorKeepsAPlainBackground),
        ]
    }

    /// An area in points, and one in fractions of the room: its bottom right quarter.
    func testAZStackStandsEachChildInItsArea() {
        onMainActor {
            let host = AndroidRenderer.running {
                ZStack {
                    Rectangle()
                        .fill(.red)
                        .area(.absolute(Rect(x: 10, y: 20, width: 30, height: 40)))
                    Rectangle()
                        .fill(.blue)
                        .area(.proportional(Rect(x: 0.5, y: 0.5, width: 0.5, height: 0.5)))
                }
            }

            host.layOut(width: 1080, height: 1920)

            let boxes = host.views(AndroidShapeView.self)
            XCTAssertEqual(boxes.count, 2)
            XCTAssertTrue(boxes[0].frame == (20, 40, 60, 80), "\(boxes[0].frame)")
            XCTAssertTrue(boxes[1].frame == (540, 960, 540, 960), "\(boxes[1].frame)")
        }
    }

    /// A motion layout's run, its phase landing where it is written: each view's holder at its rectangle, as opaque as
    /// it says, the higher rank drawn over the lower.
    func testAPlacementRunStandsAndDrawsEachChildAsItSays() throws {
        try onMainActor {
            let clock = TestClock()
            let placed = State(wrappedValue: 0.0)
            let host = AndroidRenderer.running(clock: clock) {
                VStack {
                    MotionLayout(["back", "front"], parameters: placed.projectedValue) { name in
                        Rectangle()
                            .fill(name == "back" ? .red : .blue)
                    } placements: { context, phase in
                        phase < 1
                            ? [Placement(context.bounds), Placement(context.bounds)]
                            : [Placement(Rect(x: 10, y: 20, width: 30, height: 40), zIndex: 1), Placement(Rect(x: 0, y: 0, width: 50, height: 50), opacity: 0.5)]
                    }
                    .height(200)

                    Button("Place").onClicked { placed.wrappedValue = 1 }
                }
                .motionLaw(.none, for: placed.projectedValue)
            }
            host.layOut()
            let layout = try XCTUnwrap(host.views(AndroidZStackView.self).first)
            let holders = host.views(AndroidGridView.self)
            XCTAssertEqual(holders.count, 2)

            try XCTUnwrap(host.views(AndroidButtonView.self).first).click()
            clock.now = 16
            host.frame()
            host.layOut()

            XCTAssertTrue(holders[0].frame == (20, 40, 60, 80), "\(holders[0].frame)")
            XCTAssertTrue(holders[1].frame == (0, 0, 100, 100), "\(holders[1].frame)")
            XCTAssertEqual(Java.callFloat(holders[1].reference, JavaAPI.getAlpha), 0.5, accuracy: 0.001)
            XCTAssertEqual(layout.drawingOrder, [1, 0], "the higher rank drawn last")

            let boxes = host.views(AndroidShapeView.self)
            XCTAssertTrue(boxes[0].frame == (0, 0, 60, 80), "\(boxes[0].frame)")
            XCTAssertTrue(boxes[1].frame == (0, 0, 100, 100), "\(boxes[1].frame)")
        }
    }

    /// The group holds a ZStack's children in their drawing order - by `zIndex`, ties as written - restacked by a
    /// described `zIndex`, and by a bound one in the frame.
    func testAZStackHoldsItsChildrenInTheDrawingOrder() throws {
        try onMainActor {
            let clock = TestClock()
            let host = AndroidRenderer.running(clock: clock) { LayeredBoxes() }
            host.layOut()
            let layout = try XCTUnwrap(host.views(AndroidZStackView.self).first)
            @MainActor func drawn() -> [Int32] {
                host.views(AndroidShapeView.self)
                    .sorted {
                        Java.callInt(layout.reference, TestJava.indexOfChild, .object($0.reference))
                            < Java.callInt(layout.reference, TestJava.indexOfChild, .object($1.reference))
                    }
                    .map { $0.frame.width }
            }
            XCTAssertEqual(drawn(), [40, 60, 20], "blue and green as written, red in front")

            let buttons = host.views(AndroidButtonView.self)
            buttons[0].click()
            host.layOut()
            XCTAssertEqual(drawn(), [20, 60, 40], "blue in front")

            buttons[1].click()
            clock.now = 16
            host.frame()
            host.layOut()
            XCTAssertEqual(drawn(), [20, 40, 60], "green in front, from the frame")
        }
    }

    /// A ZStack's padding narrows the room its children stand in: the whole room, and an area counted from
    /// inside it.
    func testAZStacksPaddingNarrowsItsRoom() {
        onMainActor {
            let host = AndroidRenderer.running {
                ZStack {
                    Rectangle()
                        .fill(.red)
                    Rectangle()
                        .fill(.blue)
                        .area(.absolute(Rect(x: 10, y: 20, width: 30, height: 40)))
                }
                .padding(start: 10, top: 5, end: 20, bottom: 15)
            }

            host.layOut(width: 1080, height: 1920)

            let boxes = host.views(AndroidShapeView.self)
            XCTAssertEqual(boxes.count, 2)
            XCTAssertTrue(boxes[0].frame == (20, 10, 1080 - 60, 1920 - 40), "\(boxes[0].frame)")
            XCTAssertTrue(boxes[1].frame == (40, 50, 60, 80), "\(boxes[1].frame)")
        }
    }

    /// A layout paints its own box - the fill inside the outline, a rounded corner left empty - and cuts what it
    /// holds to that shape where it clips, and not where it does not.
    func testALayoutPaintsItsBoxAndCutsWhatItHoldsWhereItClips() {
        onMainActor {
            let host = AndroidRenderer.running {
                VStack {
                    ZStack {
                        Rectangle()
                            .fill(.red)
                    }
                        .padding(10)
                        .background(Color(hex: 0x00FF00))
                        .stroke(Color(hex: 0x0000FF))
                        .lineWidth(2)
                        .shape(.roundedRectangle(20))
                        .clipsContent(true)
                        .width(100)
                        .height(80)
                        .horizontalAlignment(.start)
                    ZStack {
                        Rectangle()
                            .fill(.red)
                    }
                        .shape(.roundedRectangle(20))
                        .width(100)
                        .height(80)
                        .horizontalAlignment(.start)
                }
            }
            host.layOut()

            let layouts = host.views(AndroidZStackView.self)
            let boxes = host.views(AndroidShapeView.self)
            XCTAssertEqual(layouts.count, 2)
            guard layouts.count == 2 else { return }
            XCTAssertTrue(layouts[0].frame == (0, 0, 200, 160), "\(layouts[0].frame)")
            XCTAssertTrue(boxes[0].frame == (20, 20, 160, 120), "\(boxes[0].frame)")

            let drawn = layouts[0].pixels(at: [(100, 1), (100, 10), (1, 1), (100, 80)])
            XCTAssertEqual(
                drawn, [0xFF00_00FF, 0xFF00_FF00, 0, 0xFFFF_0000], drawn.map { String($0, radix: 16) }.description)
            XCTAssertTrue(Java.callBool(layouts[0].reference, TestJava.getClipToOutline))
            XCTAssertEqual(layouts[0].outlineRadius, 40, accuracy: 0.01)
            XCTAssertFalse(
                Java.callBool(layouts[1].reference, TestJava.getClipToOutline), "a layout that does not clip cuts nothing")
        }
    }

    /// A layout with a plain color and no outline, shape or cut keeps a plain background, and clips nothing.
    func testALayoutWithAPlainColorKeepsAPlainBackground() throws {
        try onMainActor {
            let host = AndroidRenderer.running {
                ZStack {
                    Rectangle()
                        .fill(.red)
                        .width(10)
                        .height(10)
                }
                    .background(Color(hex: 0x00FF00))
                    .width(100)
                    .height(80)
                    .horizontalAlignment(.start)
                    .verticalAlignment(.start)
            }
            host.layOut()

            let layout = try XCTUnwrap(host.views(AndroidZStackView.self).first)
            XCTAssertEqual(layout.pixels(at: [(100, 100)]), [0xFF00_FF00])
            XCTAssertFalse(Java.callBool(layout.reference, TestJava.getClipToOutline))
        }
    }
}
