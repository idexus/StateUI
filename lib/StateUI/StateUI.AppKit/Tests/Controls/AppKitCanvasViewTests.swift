// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
@_spi(Host) import StateUIConformance
import XCTest

@MainActor
final class AppKitCanvasViewTests: XCTestCase {
    /// A canvas without a drawable frame cannot prove Clear even while its red instructions remain.
    func testAnUnavailableAppKitCanvasCannotProveClear() throws {
        let app = NSApplication.shared
        let saved = app.appearance
        defer { app.appearance = saved }
        for name in [NSAppearance.Name.aqua, .darkAqua] {
            app.appearance = try XCTUnwrap(NSAppearance(named: name))
            XCTAssertEqual(app.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]), name)
            try checkClear(side: 0)
            try checkClear(side: 10)
        }
    }

    /// A shifted canvas must contain the sample that proves Clear.
    func testAShiftedCanvasNeedsAnInBoundsPixel() throws {
        try checkClear(side: 40, origin: NSPoint(x: 25, y: 0))
        try checkClear(side: 40, origin: NSPoint(x: 0, y: 25))
    }

    private func checkClear(side: CGFloat, origin: NSPoint = .zero) throws {
        let driver = ResizedCanvas(side: side, origin: origin)
        defer { driver.close() }
        var messages: [String] = []
        let index = try XCTUnwrap(CanvasFamily.cases.firstIndex { $0.name == "aDrawingTheTreeEmptiesLeavesTheCanvasBare" })
        Conformance.run(CanvasFamily.self, part: .init(index + 1, of: CanvasFamily.cases.count), on: driver,
                        report: { XCTFail($0.message) }, log: { messages.append($0) })
        XCTAssertTrue(driver.lostFrame)
        XCTAssertTrue(messages.first?.contains(": cannot obtain a complete drawing of Canvas") == true, "\(messages)")
    }

    @MainActor private final class ResizedCanvas: HostDriver {
        let driver = AppKitDriver()
        var host: String { driver.host }
        var register: HostRegister { driver.register }
        var cannot: [String: String] { driver.cannot }
        func reason(cannot ability: String) -> String? { driver.reason(cannot: ability) }
        let side: CGFloat
        let origin: NSPoint
        init(side: CGFloat, origin: NSPoint) {
            self.side = side
            self.origin = origin
        }
        var lostFrame = false
        var cleared = false
        func start(clock: DriverClock?, reducesMotion: Bool, @ViewBuilder _ page: @escaping @MainActor () -> any View) -> MountedTree {
            driver.start(clock: clock, reducesMotion: reducesMotion, page)
        }
        func step() { driver.step() }
        func turn() { driver.turn() }
        func frame() { driver.frame() }
        func close() { driver.close() }
        func held(_ property: PropertyKey, on element: MountedElement) throws -> MemberValue? { try driver.held(property, on: element) }
        func perform(_ act: DriverAction, on element: MountedElement) throws {
            // Simulate a broken Clear that changes the bounds and leaves the red drawing in place.
            XCTAssertEqual(act, .activate)
            cleared = true
        }
        func color(of element: MountedElement, at point: Point) throws -> Color? {
            guard cleared else { return try driver.color(of: element, at: point) }
            let view = try XCTUnwrap((element.native as? AppKitElement)?.view)
            let frame = view.frame
            let bounds = view.bounds
            defer {
                view.frame = frame
                view.bounds = bounds
            }
            XCTAssertNotNil(try driver.color(of: element, at: point))
            view.frame = NSRect(x: 0, y: 0, width: side, height: side)
            view.setBoundsOrigin(origin)
            if origin != .zero {
                let ink = NSPoint(x: origin.x > 0 ? 30 : 20, y: origin.y > 0 ? 30 : 20)
                XCTAssertTrue(view.bounds.contains(ink))
                XCTAssertNotNil(try driver.color(of: element, at: Point(x: ink.x, y: ink.y)), "red must still be visible")
            } else if side > 0 {
                XCTAssertNotNil(try driver.color(of: element, at: Point(x: 5, y: 5)), "red must still be visible")
            }
            lostFrame = !view.bounds.contains(NSPoint(x: point.x, y: point.y))
            return try driver.color(of: element, at: point)
        }
    }

    @MainActor
    func testEveryDrawingCommandDecodesInAuthoredOrder() throws {
        let element = Canvas {
            Draw.fillColor(.red)
            Draw.strokeColor(.blue)
            Draw.textColor(.white)
            Draw.lineWidth(2)
            Draw.fontSize(14)
            Draw.opacity(0.8)
            Draw.strokeLine(x1: 0, y1: 0, x2: 10, y2: 10)
            Draw.strokeRectangle(x: 0, y: 0, width: 10, height: 10)
            Draw.strokeRoundedRectangle(x: 0, y: 0, width: 10, height: 10, cornerRadius: 2)
            Draw.strokeEllipse(x: 0, y: 0, width: 10, height: 10)
            Draw.strokeArc(
                x: 0, y: 0, width: 10, height: 10,
                startAngle: 0, endAngle: 90, clockwise: true, closed: false)
            Draw.strokePath(PathGeometry(from: Point(x: 0, y: 0)) { path in
                path.line(to: Point(x: 10, y: 10))
            })
            Draw.fillRectangle(x: 0, y: 0, width: 10, height: 10)
            Draw.fillRoundedRectangle(x: 0, y: 0, width: 10, height: 10, cornerRadius: 2)
            Draw.fillEllipse(x: 0, y: 0, width: 10, height: 10)
            Draw.fillArc(
                x: 0, y: 0, width: 10, height: 10,
                startAngle: 0, endAngle: 90, clockwise: true)
            Draw.fillPath(PathGeometry(from: Point(x: 0, y: 0)) { path in
                path.line(to: Point(x: 10, y: 0))
                path.line(to: Point(x: 10, y: 10))
                path.close()
            })
            Draw.text("text", x: 0, y: 0, width: 20, height: 10)
            Draw.translate(2, 3)
            Draw.rotate(30)
            Draw.scale(2)
            Draw.saveGraphics()
            Draw.restoreGraphics()
        }
        let value = try XCTUnwrap(element.node.properties[.drawing])
        let view = AppKitCanvasView()

        view.apply(Self.drawing(value))

        XCTAssertEqual(view.instructionsForTesting.count, 23, "every kind read")
        XCTAssertEqual(view.instructionsForTesting.last, .restoreGraphics)
    }

    @MainActor
    func testFillCommandsRenderIntoTheNativeBitmap() throws {
        let element = Canvas {
            Draw.fillColor(.red)
            Draw.fillRectangle(x: 10, y: 10, width: 20, height: 20)
        }
        let view = AppKitCanvasView()
        view.frame = NSRect(x: 0, y: 0, width: 40, height: 40)
        view.apply(Self.drawing(try XCTUnwrap(element.node.properties[.drawing])))

        let image = try bitmap(of: view)

        XCTAssertGreaterThan(image.colorAt(x: 15, y: 15)?.redComponent ?? 0, 0.9)
        XCTAssertEqual(image.colorAt(x: 2, y: 2)?.alphaComponent ?? 0, 0, accuracy: 0.01)
    }

    /// A canvas draws inside its own frame, as a canvas does on every other
    /// platform: an instruction that reaches past the edge is cut there, not
    /// painted over whatever stands beside the canvas.
    @MainActor
    func testADrawingIsCutAtTheCanvasEdge() throws {
        let element = Canvas {
            Draw.fillColor(.red)
            Draw.fillRectangle(x: 0, y: 0, width: 80, height: 20)
        }
        let view = AppKitCanvasView()
        view.frame = NSRect(x: 0, y: 0, width: 20, height: 20)
        view.apply(Self.drawing(try XCTUnwrap(element.node.properties[.drawing])))

        let image = try bitmap(of: view, width: 80)

        XCTAssertGreaterThan(image.colorAt(x: 10, y: 10)?.redComponent ?? 0, 0.9, "inside")
        XCTAssertEqual(
            image.colorAt(x: 50, y: 10)?.alphaComponent ?? 1, 0, accuracy: 0.01, "past the edge")
    }

    @MainActor
    func testHostPatchMapsTheDrawing() throws {
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false)
        defer { host.finish() }
        let element = Canvas {
            Draw.fillColor(.blue)
            Draw.fillEllipse(x: 0, y: 0, width: 20, height: 20)
        }
        var canvas = HostPatch(id: .named("canvas"), type: .canvas)
        canvas.properties[.drawing] = try XCTUnwrap(element.node.properties[.drawing])

        host.applyForTesting(tree(canvas))
        let native = try XCTUnwrap(
            host.viewForTesting(id: .named("canvas")) as? AppKitCanvasView)
        XCTAssertEqual(native.instructionsForTesting.count, 2)
        XCTAssertEqual(native.instructionsForTesting.last, .fillEllipse(Rect(x: 0, y: 0, width: 20, height: 20)))
    }

    /// A drawing as the tree holds it, as its contract declares it.
    private static func drawing(_ value: MemberValue) -> [DrawCommand] {
        value.values?.compactMap(DrawCommand.init(memberValue:)) ?? []
    }
}

#endif
