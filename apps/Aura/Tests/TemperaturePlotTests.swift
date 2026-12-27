// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import StateUITesting
import XCTest

@testable import AuraUI

@MainActor
final class TemperaturePlotTests: XCTestCase {
    func testSeriesKeepsItsLaneCountAndRejectsBadValues() throws {
        let values = [2.0, 3, 5, 7, 9, 10]
        let hours = try XCTUnwrap(MotionVector<6>(values))
        XCTAssertEqual(MotionVector<6>(carried: hours.carried), hours)
        XCTAssertNil(MotionVector<8>(carried: hours.carried))
        XCTAssertNil(MotionVector<6>([2, 3, .infinity, 7, 9, 10]))
        XCTAssertNil(MotionVector<6>(carried: .lanes([2, 3, .nan, 7, 9, 10])))
    }

    func testDaySelectionKeepsTheSameCanvasAndUnitsDoNotMoveIt() async throws {
        let model = WeatherDesk()
        let report = try ForecastFixture.report()
        let clock = TestClock()
        let room = TestLayout(size: Size(width: 650, height: 360))
        let window = try await TestWindow(configuration: .init(layout: room), clock: clock) {
            HourCard(model: model, report: report, band: .regular)
        }
        let chart = try window.element("hours.curve")
        let identity = try chart.presentation().generation
        let first = try XCTUnwrap(chart.value(CanvasContract.drawing))
        XCTAssertFalse(first.isEmpty)
        model.selectDay(3)
        try await window.flush()
        try await clock.advance(by: .milliseconds(210), step: .milliseconds(50))
        let middle = try XCTUnwrap(chart.value(CanvasContract.drawing))
        try await clock.advance(by: .milliseconds(500), step: .milliseconds(50))
        let last = try XCTUnwrap(chart.value(CanvasContract.drawing))
        XCTAssertTrue(first != middle && middle != last && first != last)
        XCTAssertEqual(try window.element("hours.curve").presentation().generation, identity)
        model.fahrenheit.toggle()
        try await window.flush()
        try await clock.advance(by: .milliseconds(250), step: .milliseconds(50))
        XCTAssertTrue(try chart.value(CanvasContract.drawing) == last)
        try await window.close()
    }

    func testCurveFillAndDotsShareTheHalfwaySample() async throws {
        let series = State(wrappedValue: Array(repeating: 2.0, count: 8))
        let clock = TestClock()
        let room = TestLayout(size: Size(width: 512, height: 88))
        let window = try await TestWindow(configuration: .init(layout: room), clock: clock) {
            TemperaturePlot(values: series.wrappedValue, domain: 0...12)
        }
        let canvas = try window.element("hours.curve")
        series.wrappedValue = Array(repeating: 7.0, count: 8)
        try await window.flush()
        try await clock.advance(by: .milliseconds(280), step: .milliseconds(40))

        // 4.5°C at half time maps to y = 53. Each hour occupies 64 points.
        let drawing = try XCTUnwrap(canvas.value(CanvasContract.drawing))
        var curve = PathGeometry(from: Point(x: 32, y: 53))
        for x in stride(from: 96.0, through: 480.0, by: 64) {
            let control = Point(x: x - 32, y: 53)
            curve.cubic(to: Point(x: x, y: 53), control1: control, control2: control)
        }
        var area = curve
        area.line(to: Point(x: 480, y: 87))
        area.line(to: Point(x: 32, y: 87))
        area.close()
        XCTAssertTrue(drawing.contains(Draw.strokePath(curve)), "The open curve follows the channel")
        XCTAssertTrue(drawing.contains(Draw.fillPath(area)), "The fill closes against the baseline")
        for x in stride(from: 32.0, through: 480.0, by: 64) {
            XCTAssertTrue(drawing.contains(Draw.fillEllipse(x: x - 4.6, y: 53 - 4.6, width: 9.2, height: 9.2)))
        }

        // A resize reprojects this sample and keeps the original end time.
        try await window.resize(to: Size(width: 384, height: 88))
        let resized = try XCTUnwrap(canvas.value(CanvasContract.drawing))
        XCTAssertTrue(resized.contains(Draw.fillEllipse(x: 24 - 4.6, y: 53 - 4.6, width: 9.2, height: 9.2)))
        try await clock.advance(by: .milliseconds(280), step: .milliseconds(40))
        let final = try XCTUnwrap(canvas.value(CanvasContract.drawing))
        XCTAssertTrue(final.contains(Draw.fillEllipse(x: 24 - 4.6, y: 38 - 4.6, width: 9.2, height: 9.2)))
        try await window.close()
    }

    func testPresentationTravelsAndCanBeRedirected() async throws {
        for count in [6, 8] {
            let monday = Array([2.0, 3, 5, 7, 9, 10, 9, 8].prefix(count))
            let tuesday = Array([7.0, 8, 7, 5, 4, 4, 5, 6].prefix(count))
            let wednesday = Array([4.0, 6, 8, 10, 8, 6, 4, 2].prefix(count))
            let data = State(wrappedValue: monday)
            let clock = TestClock()
            let size = Size(width: Double(count) * 64, height: 88)
            let window = try await TestWindow(configuration: .init(layout: TestLayout(size: size)), clock: clock) {
                TemperaturePlot(values: data.wrappedValue, domain: 0...12)
            }
            let canvas = try window.element("hours.curve")
            let generation = try canvas.presentation().generation
            func drawing() throws -> [DrawCommand] {
                try XCTUnwrap(canvas.value(CanvasContract.drawing))
            }
            func expected(_ values: [Double]) -> [DrawCommand] {
                plotCommands(values, size: size, domain: 0...12)
            }
            let initial = try drawing()
            XCTAssertTrue(initial == expected(monday), "Initial drawing, \(count) points")
            data.wrappedValue = tuesday
            try await window.flush()
            XCTAssertTrue(try drawing() == initial, "Keep the first frame when changing the destination")
            try await clock.advance(by: .milliseconds(260), step: .milliseconds(50))
            let half = try drawing()
            XCTAssertFalse(half == initial, "The curve should be moving")
            XCTAssertFalse(half == expected(tuesday), "It must not snap")
            data.wrappedValue = wednesday
            try await window.flush()
            XCTAssertTrue(try drawing() == half, "Redirect from the displayed sample")
            try await clock.advance(by: .milliseconds(750), step: .milliseconds(50))
            XCTAssertTrue(try drawing() == expected(wednesday), "Reach the latest samples")
            XCTAssertEqual(try window.element("hours.curve").presentation().generation, generation)
            try await window.close()
        }
    }

    func testPlaybackSharesHoursAndStopsOnManualInput() throws {
        let model = WeatherDesk()
        let report = try ForecastFixture.report()
        for width in [1024.0, 375.0] {
            let count = ForecastWidth.rule.value(at: width).hours
            model.selectDay(2)
            model.move(1, count: count)
            model.togglePlayback(in: report, count: count)
            XCTAssertTrue(model.playing)
            let hours = model.plottedHours(in: report, count: count).map(\.title)
            model.day = 6
            XCTAssertEqual(model.plottedHours(in: report, count: count).map(\.title), hours)
            XCTAssertEqual(hours.count, count)
            model.move(-1, count: count)
            XCTAssertFalse(model.playing)
            model.togglePlayback(in: report, count: count)
            model.selectDay(1)
            XCTAssertFalse(model.playing)
            XCTAssertNil(model.comparisonHour)
        }
    }
}
