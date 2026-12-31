// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIWinUI
@testable import StateUIWinUIDriver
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

final class WinUIZStackViewTests: XCTestCase {
    /// A custom layout's run, its phase landing where it is written: each view's holder at its rectangle, as opaque as
    /// it says, the higher rank drawn over the lower.
    func testAPlacementRunStandsAndDrawsEachChildAsItSays() throws {
        try onUIThread {
            let clock = DriverClock()
            let placed = State(wrappedValue: 0.0)
            let host = WinUIRuntime.running(clock: clock) {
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
            let layout = try XCTUnwrap(host.views(WinUIZStackView.self).first)
            let holders = host.views(WinUIGridView.self)
            XCTAssertEqual(holders.count, 2)

            try XCTUnwrap(host.views(WinUIButtonView.self).first).invoke()
            clock.now = 16
            host.frame()

            XCTAssertTrue(holders[0].frame == (10, 20, 30, 40), "\(holders[0].frame)")
            XCTAssertTrue(holders[1].frame == (0, 0, 50, 50), "\(holders[1].frame)")
            XCTAssertEqual(holders[1].drawnOpacity, 0.5, accuracy: 0.001)
            let drawn = layout.pixels(at: [(20, 30), (45, 10)])
            XCTAssertEqual(drawn[0], red, "the higher rank drawn over the lower one")
            XCTAssertTrue(
                [0x7F00_007F, 0x8000_0080].contains(drawn[1]),
                "the lower one half opaque - a GPU rounds the half down, WARP up: \(String(drawn[1], radix: 16))")
        }
    }

    /// The drawing order is by `zIndex`, ties as written - restacked by a described `zIndex`, and by a bound one in
    /// the frame: the middle of the three shows the one in front.
    func testAZStackDrawsItsChildrenInTheirOrder() throws {
        try onUIThread {
            let clock = DriverClock()
            let host = WinUIRuntime.running(clock: clock) { LayeredBoxes() }
            let layout = try XCTUnwrap(host.views(WinUIZStackView.self).first)
            let middle = [(20.0, 20.0)]
            XCTAssertEqual(layout.pixels(at: middle), [red], "red in front")

            let buttons = host.views(WinUIButtonView.self)
            buttons[0].invoke()
            XCTAssertEqual(layout.pixels(at: middle), [blue], "blue in front")

            buttons[1].invoke()
            clock.now = 16
            host.frame()
            XCTAssertEqual(layout.pixels(at: middle), [green], "green in front, from the frame")
        }
    }

    /// A layout paints its own box - the outline, the fill inside it, a rounded corner left empty - and cuts what
    /// it holds to that shape where it clips, and not where it does not.
    func testALayoutPaintsItsBoxAndCutsWhatItHoldsWhereItClips() {
        onUIThread {
            let host = WinUIRuntime.running {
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

            let layouts = host.views(WinUIZStackView.self)
            let boxes = host.views(WinUIShapeView.self)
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
    /// answers as it did and rests.
    func testAVariantOnlyMeasuredKeepsItsSize() throws {
        try onUIThread {
            let chosen = Received<(best: Int, wide: Double)>()
            let host = WinUIRuntime.running {
                Layout([0, 1]) { index in
                    Button(index == 0 ? "Wide" : "Narrow") {}.width(index == 0 ? 150 : 60).height(30).id(index == 0 ? "wide" : "narrow")
                } placements: { context in
                    let wide = context.subviews[0].sizeThatFits().width
                    let best = wide <= context.bounds.width ? 0 : 1
                    chosen.values.append((best, wide))
                    return context.subviews.indices.map { index in
                        index == best ? Placement(Rect(x: 0, y: 0, width: 60, height: 30)) : .measureOnly
                    }
                }
                .width(120).height(40)
            }
            defer { host.finish() }
            host.settle { chosen.values.last?.best == 1 }
            for _ in 0..<5 { _ = host.frame() }
            chosen.values = []
            let layout = try XCTUnwrap(host.runtime.tree.root?.first(type: .layout))
            for step in 0..<10 {
                // Asked again, as a view sized anew or a word written has it asked.
                layout.saysItsMeasure()
                _ = layout.placeForTesting(in: Size(width: 120, height: 40))
                _ = host.frame()
                XCTAssertEqual(chosen.values.last?.wide, 150, "asked again \(step)")
            }
            XCTAssertFalse(chosen.values.contains { $0.best == 0 }, "the narrow one all along: \(chosen.values)")
        }
    }
}
