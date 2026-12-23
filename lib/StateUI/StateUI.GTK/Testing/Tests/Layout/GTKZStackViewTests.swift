// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIGTK
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIGTK
@testable import StateUIGTKDriver
import StateUIConformance
import XCTest

/// Three layers, one inside another: red 10 wide, blue 20, green 30. A button raises blue by a described `zIndex`,
/// another green by a bound one.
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
            .width(40)
            .height(40)
            .alignment(horizontal: .start)

            Button("Blue") { blueInFront = true }
            Button("Green") { green = 5 }
        }
    }
}

private let red: UInt32 = 0xFFFF_0000
private let green: UInt32 = 0xFF00_8000
private let blue: UInt32 = 0xFF00_00FF

@MainActor
final class GTKZStackViewTests: XCTestCase {
    /// An area in logical pixels, and one in fractions of the room: its bottom right quarter.
    func testAZStackStandsEachChildInItsArea() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                ZStack {
                    Rectangle()
                        .fill(.red)
                        .area(.absolute(Rect(x: 10, y: 20, width: 30, height: 40)))
                    Rectangle()
                        .fill(.blue)
                        .area(.proportional(Rect(x: 0.5, y: 0.5, width: 0.5, height: 0.5)))
                }
            }
            let room = try XCTUnwrap(host.views(GTKZStackView.self).first).frame

            let boxes = host.views(GTKShapeView.self)
            XCTAssertEqual(boxes.count, 2)
            XCTAssertTrue(boxes[0].frame == (10, 20, 30, 40), "\(boxes[0].frame)")
            XCTAssertEqual(boxes[1].frame.x, room.width / 2, accuracy: 0.5, "\(boxes[1].frame) in \(room)")
            XCTAssertEqual(boxes[1].frame.y, room.height / 2, accuracy: 0.5)
            XCTAssertEqual(boxes[1].frame.width, room.width / 2, accuracy: 0.5)
            XCTAssertEqual(boxes[1].frame.height, room.height / 2, accuracy: 0.5)
        }
    }

    /// A custom layout's run, its phase landing where it is written: each view's holder at its rectangle, as opaque as
    /// it says, the higher rank drawn over the lower.
    func testAPlacementRunStandsAndDrawsEachChildAsItSays() throws {
        try onUIThread {
            let clock = DriverClock()
            let placed = State(wrappedValue: 0.0)
            let host = GTKRuntime.running(clock: clock) {
                VStack {
                    Layout(["back", "front"], parameters: placed.projectedValue) { name in
                        Rectangle()
                            .fill(name == "back" ? .red : .blue)
                    } placements: { context, phase in
                        phase < 1
                            ? [Placement(context.bounds), Placement(context.bounds)]
                            : [Placement(Rect(x: 10, y: 20, width: 30, height: 40), zIndex: 1), Placement(Rect(x: 0, y: 0, width: 50, height: 50), opacity: 0.5)]
                    }
                    .height(200)

                    Button("Place") { placed.wrappedValue = 1 }
                }
                .motionLaw(.none, for: placed.projectedValue)
            }
            let layout = try XCTUnwrap(host.views(GTKZStackView.self).first)
            let holders = host.views(GTKGridView.self)
            XCTAssertEqual(holders.count, 2)

            try XCTUnwrap(host.views(GTKButtonView.self).first).click()
            clock.now = 16
            host.frame()

            XCTAssertTrue(holders[0].frame == (10, 20, 30, 40), "\(holders[0].frame)")
            XCTAssertTrue(holders[1].frame == (0, 0, 50, 50), "\(holders[1].frame)")
            XCTAssertEqual(holders[1].drawnOpacity, 0.5, accuracy: GTKView.opacityStep)
            let drawn = layout.pixels(at: [(20, 30), (45, 10)])
            XCTAssertEqual(drawn[0], red, "the higher rank drawn over the lower one")
            XCTAssertTrue(near(drawn[1], 0x7F00_007F), "the lower one half opaque: \(String(drawn[1], radix: 16))")
        }
    }

    /// The drawing order is by `zIndex`, ties as written - restacked by a described `zIndex`, and by a bound one in
    /// the frame: the middle of the three shows the one in front.
    func testAZStackDrawsItsChildrenInTheirOrder() throws {
        try onUIThread {
            let clock = DriverClock()
            let host = GTKRuntime.running(clock: clock) { LayeredBoxes() }
            let layout = try XCTUnwrap(host.views(GTKZStackView.self).first)
            let middle = [(20.0, 20.0)]
            XCTAssertEqual(layout.pixels(at: middle), [red], "red in front")

            let buttons = host.views(GTKButtonView.self)
            buttons[0].click()
            XCTAssertEqual(layout.pixels(at: middle), [blue], "blue in front")

            buttons[1].click()
            clock.now = 16
            host.frame()
            XCTAssertEqual(layout.pixels(at: middle), [green], "green in front, from the frame")
        }
    }

    /// A ZStack's padding narrows the room its children stand in: the whole room, and an area counted from
    /// inside it.
    func testAZStacksPaddingNarrowsItsRoom() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                ZStack {
                    Rectangle()
                        .fill(.red)
                    Rectangle()
                        .fill(.blue)
                        .area(.absolute(Rect(x: 10, y: 20, width: 30, height: 40)))
                }
                .padding(start: 10, top: 5, end: 20, bottom: 15)
            }
            let room = try XCTUnwrap(host.views(GTKZStackView.self).first).frame

            let boxes = host.views(GTKShapeView.self)
            XCTAssertEqual(boxes.count, 2)
            XCTAssertTrue(boxes[0].frame == (10, 5, room.width - 30, room.height - 20), "\(boxes[0].frame) in \(room)")
            XCTAssertTrue(boxes[1].frame == (20, 25, 30, 40), "\(boxes[1].frame)")
        }
    }

    /// A card tipped about its vertical axis is drawn through the core's matrix, the perspective's division
    /// included: GTK draws its far corner where the matrix sends it.
    func testATurnInDepthIsDrawnThroughTheCoresMatrix() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                VStack {
                    Rectangle()
                        .fill(.red)
                        .width(100)
                        .height(40)
                        .rotationY(60)
                        .alignment(horizontal: .start)
                }
            }
            let box = try XCTUnwrap(host.views(GTKShapeView.self).first)
            let place = try XCTUnwrap(box.placed)
            let matrix = HostDrawingTransform(rotationY: 60).matrix(width: 100, height: 40)
            let w = 100 * matrix.m14 + 40 * matrix.m24 + matrix.m44
            let x = (100 * matrix.m11 + 40 * matrix.m21 + matrix.m41) / w
            let y = (100 * matrix.m12 + 40 * matrix.m22 + matrix.m42) / w

            let drawn = box.drawn((100, 40))
            XCTAssertEqual(drawn.x, place.x + x, accuracy: 0.05)
            XCTAssertEqual(drawn.y, place.y + y, accuracy: 0.05)
            XCTAssertLessThan(drawn.x - place.x, 75, "the far edge nearer the middle than a turn with no perspective")
        }
    }

    /// A layout paints its own box - the outline, the fill inside it, a rounded corner left empty - and cuts what
    /// it holds to that shape where it clips, and not where it does not.
    func testALayoutPaintsItsBoxAndCutsWhatItHoldsWhereItClips() {
        onUIThread {
            let host = GTKRuntime.running {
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
                        .alignment(horizontal: .start)
                    ZStack {
                        Rectangle()
                            .fill(.red)
                    }
                        .shape(.roundedRectangle(20))
                        .width(100)
                        .height(80)
                        .alignment(horizontal: .start)
                    ZStack {
                        Rectangle()
                            .fill(.red)
                    }
                        .shape(.roundedRectangle(20))
                        .clipsContent(true)
                        .width(100)
                        .height(80)
                        .alignment(horizontal: .start)
                }
            }

            let layouts = host.views(GTKZStackView.self)
            let boxes = host.views(GTKShapeView.self)
            XCTAssertEqual(layouts.count, 3)
            guard layouts.count == 3 else { return }
            XCTAssertTrue(layouts[0].frame == (0, 0, 100, 80), "\(layouts[0].frame)")
            XCTAssertTrue(boxes[0].frame == (10, 10, 80, 60), "\(boxes[0].frame)")

            let drawn = layouts[0].pixels(at: [(50, 0.5), (50, 5), (0.5, 0.5), (50, 40)])
            XCTAssertEqual(drawn, [blue, 0xFF00_FF00, 0, red], drawn.map { String($0, radix: 16) }.description)
            XCTAssertEqual(layouts[1].pixels(at: [(0.5, 0.5)]), [red], "a layout that does not clip cuts nothing")
            XCTAssertEqual(
                layouts[2].pixels(at: [(0.5, 0.5), (50, 40)]), [0, red], "one that clips cuts its child's corner")
        }
    }

    /// A VARIANT ONLY MEASURED KEEPS ITS SIZE, SO THE CHOICE STANDS: the program asked again in the room it was asked in
    /// answers as it did and rests - while the variant left out is drawn nowhere, takes no focus and is read by nobody.
    func testAVariantOnlyMeasuredKeepsItsSize() throws {
        try onUIThread {
            let chosen = Received<Int>()
            let host = GTKRuntime.running {
                Layout([0, 1]) { index in
                    Button(index == 0 ? "Wide" : "Narrow") {}.width(index == 0 ? 150 : 60).height(30).id(index == 0 ? "wide" : "narrow")
                } placements: { context in
                    let best = context.subviews[0].sizeThatFits().width <= context.bounds.width ? 0 : 1
                    chosen.values.append(best)
                    return context.subviews.indices.map { index in
                        index == best ? Placement(Rect(x: 0, y: 0, width: 60, height: 30)) : .measureOnly
                    }
                }
                .width(120).height(40)
            }
            defer { host.finish() }
            let mapped = { (id: String) in host.view(id: .named(id)).map { gtk_widget_get_mapped($0.widget) != 0 } }
            host.settle { mapped("narrow") == true && mapped("wide") == false }
            chosen.values = []
            for _ in 0..<20 { host.frame() }
            XCTAssertFalse(chosen.values.contains(0), "the narrow one all along: \(chosen.values)")
            XCTAssertEqual(mapped("narrow"), true)
            XCTAssertEqual(mapped("wide"), false, "drawn nowhere")
        }
    }

    /// A VIEW ONLY MEASURED STAYS UNMAPPED IN ANOTHER PANEL: GTK maps again whatever leaves its parent.
    func testAViewOnlyMeasuredStaysUnmappedAsItMoves() throws {
        try onUIThread {
            let host = GTKRuntime.running { VStack { Rectangle().id("moved") } }
            defer { host.finish() }
            let moved = try XCTUnwrap(host.view(id: .named("moved")))
            let other = GTKZStackView()
            moved.setMeasuredOnly(true)
            XCTAssertEqual(gtk_widget_get_child_visible(moved.widget), 0)
            other.setChildren([moved])
            XCTAssertEqual(gtk_widget_get_child_visible(moved.widget), 0, "put in another panel")
            moved.setMeasuredOnly(false)
            XCTAssertNotEqual(gtk_widget_get_child_visible(moved.widget), 0, "shown again")
            other.setChildren([])
        }
    }
}
