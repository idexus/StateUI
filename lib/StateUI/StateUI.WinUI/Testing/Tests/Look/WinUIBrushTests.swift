// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWinUI
@testable import StateUIWinUIDriver
import StateUIConformance
import XCTest

private let red: UInt32 = 0xFFFF_0000
private let blue: UInt32 = 0xFF00_00FF

/// Red out to 0.6 of the reach from the middle, blue past it: the edge between says how far the gradient reaches.
private let circle = Brush.radialGradient([
    GradientStop(Color(red: 255, green: 0, blue: 0), 0), GradientStop(Color(red: 255, green: 0, blue: 0), 0.6),
    GradientStop(Color(red: 0, green: 0, blue: 255), 0.6), GradientStop(Color(red: 0, green: 0, blue: 255), 1),
])

final class WinUIBrushTests: XCTestCase {
    func testAcrylicFollowsTheMaterialOfABoxAndAFigure() throws {
        try onUIThread {
            let material = State(wrappedValue: Material.blur(.regular))
            let host = WinUIRuntime.running {
                VStack {
                    ZStack { Text("Panel") }.background(material.wrappedValue)
                        .shape(.roundedRectangle(14)).width(200).height(76)
                    Ellipse().fill(material.wrappedValue).width(180).height(56)
                }
            }
            let driver = WinUIDriver()
            let panel = try XCTUnwrap(host.views(WinUIZStackView.self).first)
            let shape = try XCTUnwrap(host.views(WinUIShapeView.self).first)
            @MainActor func fills() throws -> [String] {
                try [driver.read(panel, "box.fill"), driver.read(shape, "fill")]
            }
            let first = try fills()
            XCTAssertTrue(first.allSatisfy { $0.hasPrefix("acrylic ") }, "\(first)")
            for next in [Material.blur(.thin), .blur(.thin.tint(.red)), .color(.blue), .color(.transparent), .glass(.regular)] {
                let before = try fills()
                material.wrappedValue = next
                host.settle { (try? fills()) != before }
                let after = try fills()
                XCTAssertNotEqual(after, before)
                XCTAssertEqual(after.first, after.last)
                XCTAssertEqual(after.first?.hasPrefix("acrylic "), HostMaterial(next.memberValue).blur != nil)
            }
        }
    }

    /// A radial gradient is a circle whatever it paints: on a box 200 by 100 it reaches 100 down as across, so 40
    /// above the middle is red - an ellipse would reach 50 down and paint it blue.
    func testARadialGradientIsACircleOnAWideBox() throws {
        try onUIThread {
            let host = WinUIRuntime.running {
                VStack {
                    ZStack {}.background(circle).width(200).height(100)
                    Rectangle()
                        .fill(circle)
                        .width(200)
                        .height(100)
                    Text("").background(circle).width(200).height(100)
                    Button("").background(circle).width(200).height(100)
                }
                .alignment(horizontal: .start, vertical: .top)
            }
            let painted: [WinUIView] = [
                try XCTUnwrap(host.views(WinUIZStackView.self).first), try XCTUnwrap(host.views(WinUIShapeView.self).first),
                try XCTUnwrap(host.views(WinUITextView.self).first), try XCTUnwrap(host.views(WinUIButtonView.self).first),
            ]
            for view in painted {
                XCTAssertEqual(view.pixels(at: [(100, 10), (30, 50)]), [red, blue], "\(type(of: view))")
            }
        }
    }

    /// A figure paints no ground of its own and takes none: a rectangle stays its color under a background, and an
    /// ellipse's corner, outside its oval, stays clear.
    func testAFigureTakesNoBackground() {
        onUIThread {
            let host = WinUIRuntime.running {
                VStack {
                    Rectangle()
                        .fill(Color(hex: 0x0000FF))
                        .background(Color(hex: 0xFF0000))
                        .width(40)
                        .height(40)
                    Ellipse()
                        .fill(Color(hex: 0x0000FF))
                        .background(Color(hex: 0xFF0000))
                        .width(40)
                        .height(40)
                }
                .alignment(horizontal: .start, vertical: .top)
            }
            let figures = host.views(WinUIShapeView.self)
            XCTAssertEqual(figures.count, 2)
            guard figures.count == 2 else { return }
            let (box, oval) = (figures[0], figures[1])
            XCTAssertEqual(box.pixels(at: [(20, 20)]), [blue], "the rectangle's own color")
            XCTAssertEqual(oval.pixels(at: [(1, 1), (20, 20)]), [0, blue], "clear outside the oval")
        }
    }

    /// A box that changes its size is painted again for the new one: turned 100 by 200, 40 left of the middle is
    /// red.
    func testARadialGradientIsPaintedAgainAtANewSize() throws {
        try onUIThread {
            let tall = State(wrappedValue: false)
            let host = WinUIRuntime.running {
                VStack {
                    ZStack {}.background(circle).width(tall.wrappedValue ? 100 : 200).height(tall.wrappedValue ? 200 : 100)
                }
                .alignment(horizontal: .start, vertical: .top)
            }
            let box = try XCTUnwrap(host.views(WinUIZStackView.self).first)

            tall.wrappedValue = true
            host.settle { box.frame.height == 200 }
            host.layOut()
            XCTAssertEqual(box.pixels(at: [(10, 100), (50, 170)]), [red, blue])
        }
    }
}
