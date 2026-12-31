// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
import StateUITesting
import XCTest

@MainActor
final class CanvasFrameTests: XCTestCase {
    func testVelocityAloneChangesTheDrawing() async throws {
        let amount = State(wrappedValue: 2.0)
        var speed = 0.0
        let clock = TestClock()
        let room = TestLayout(size: Size(width: 100, height: 24))
        let window = try await TestWindow(configuration: .init(layout: room), clock: clock) {
            Canvas(sampling: amount.projectedValue) { _, sample in
                Draw.fillRectangle(x: sample.value, y: sample.destination, width: sample.velocity, height: 10)
            }
            .accessibilityIdentifier("speed")
            .engine(animating: amount.projectedValue) { _, motion in
                guard motion.destination == 8 else { return .wait }
                speed += 1
                motion.update(value: 2, velocity: speed)
                return .again
            }
        }
        let plot = try window.element("speed")
        amount.wrappedValue = 8
        try await window.flush()
        for _ in 1...3 {
            let previous = speed
            try await clock.advance(by: .milliseconds(16), step: .milliseconds(16))
            XCTAssertGreaterThan(speed, previous)
            try plot.expect(CanvasContract.drawing, [
                Draw.fillRectangle(x: 2, y: 8, width: speed, height: 10)
            ])
        }
        try await window.close()
    }

    func testAppearanceRecolorsTheSameCanvasWithoutAnotherPosition() async throws {
        let room = TestLayout(size: Size(width: 100, height: 24))
        let color = Color(light: .red, dark: .blue)
        let canvas = Canvas { _ in Draw.fillColor(color) }.accessibilityIdentifier("color")
        let window = try await TestWindow(configuration: .init(layout: room), motionLaw: .none) { canvas }
        let plot = try window.element("color")
        let generation = try plot.presentation().generation
        HostBoundary.setTheme(.light)
        try await window.flush()
        try plot.expect(CanvasContract.drawing, [Draw.fillColor(.red)])
        HostBoundary.setTheme(.dark)
        try await window.flush()
        try plot.expect(CanvasContract.drawing, [Draw.fillColor(.blue)])
        HostBoundary.setTheme(.light)
        try await window.flush()
        try plot.expect(CanvasContract.drawing, [Draw.fillColor(.red)])
        XCTAssertEqual(try plot.presentation().generation, generation)
        try await window.close()
    }

    func testResizingAndRetargetingTogetherUsesTheNewRoomAndKeepsThePosition() async throws {
        let amount = State(wrappedValue: 0.0)
        let width = State(wrappedValue: 100.0)
        let room = TestLayout(size: Size(width: 200, height: 24))
        let clock = TestClock()
        let window = try await TestWindow(configuration: .init(layout: room), motionLaw: .none, clock: clock) {
            Canvas(sampling: amount.projectedValue) { size, position in
                Draw.fillRectangle(x: position.destination, y: 0, width: size.width * position.value, height: 10)
            }
            .width(width.wrappedValue)
            .accessibilityIdentifier("plot")
            .motionLaw(.eased(.milliseconds(400), curve: .linear), for: amount.projectedValue)
        }
        let plot = try window.element("plot")
        amount.wrappedValue = 1
        try await window.flush()
        try await clock.advance(by: .milliseconds(200), step: .milliseconds(40))
        try plot.expect(CanvasContract.drawing, [Draw.fillRectangle(x: 1, y: 0, width: 50, height: 10)])
        width.wrappedValue = 160
        amount.wrappedValue = 0
        try await window.flush()
        try plot.expect(CanvasContract.drawing, [Draw.fillRectangle(x: 0, y: 0, width: 80, height: 10)])
        try await clock.advance(by: .milliseconds(200), step: .milliseconds(40))
        // The second run inherits 2.5 units per second. Halfway its position is 0.4375.
        try plot.expect(CanvasContract.drawing, [Draw.fillRectangle(x: 0, y: 0, width: 70, height: 10)])
        try await clock.advance(by: .milliseconds(200), step: .milliseconds(40))
        try plot.expect(CanvasContract.drawing, [Draw.fillRectangle(x: 0, y: 0, width: 0, height: 10)])
        try await window.close()
    }
}
