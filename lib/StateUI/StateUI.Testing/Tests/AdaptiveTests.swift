// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import StateUITesting
import XCTest

@MainActor
final class AdaptiveTests: XCTestCase {
    func testWidthStartsInAnAutomaticRowAndHeightStartsInAnAutomaticColumn() async throws {
        let room = TestLayout(size: Size(width: 710, height: 360))
        let window = try await TestWindow(configuration: .init(layout: room), motionLaw: .none) {
            ZStack {
                Grid {
                    Adaptive(byWidth: Thresholds(false).from(640, true)) { wide in
                        Text(wide ? "wide" : "narrow").height(32).accessibilityIdentifier("width")
                    }
                    Rectangle().gridRow(1)
                }.columns(.fill).rows(.automatic, .fill)
                Grid {
                    Adaptive(byHeight: Thresholds(false).from(360, true)) { tall in
                        Text(tall ? "tall" : "short").width(80).accessibilityIdentifier("height")
                    }
                    Rectangle().gridColumn(1)
                }.columns(.automatic, .fill).rows(.fill)
            }
        }
        let width = try window.element("width")
        let height = try window.element("height")
        let initial = try height.presentation().generation
        try width.expect(TextElementContract.text, "wide")
        try height.expect(TextElementContract.text, "tall")
        XCTAssertEqual(try width.frame().height, 32)
        XCTAssertEqual(try height.frame().width, 80)
        try await window.resize(to: Size(width: 639, height: 359))
        try width.expect(TextElementContract.text, "narrow")
        try height.expect(TextElementContract.text, "short")
        try await window.resize(to: Size(width: 640, height: 360))
        try width.expect(TextElementContract.text, "wide")
        try height.expect(TextElementContract.text, "tall")
        XCTAssertEqual(try height.presentation().generation, initial)
        XCTAssertTrue(window.complaints.isEmpty)
        try await window.close()
    }

    func testHeightRuleReevaluatesItsLastMeasurementAndSkipsTheSameBand() async throws {
        let limit = State(wrappedValue: 200.0)
        var builds = 0
        func content(_ tall: Bool) -> some View {
            builds += 1
            return Text(tall ? "tall" : "short").accessibilityIdentifier("choice")
        }
        let layout = TestLayout(size: Size(width: 250, height: 180))
        let window = try await TestWindow(configuration: .init(layout: layout)) {
            Adaptive(byHeight: Thresholds(false).from(limit.wrappedValue, true)) { tall in content(tall) }
        }
        let initial = builds
        try await window.resize(to: Size(width: 380, height: 190))
        XCTAssertEqual(builds, initial)
        limit.wrappedValue = 190
        try await window.flush()
        try window.element("choice").expect(TextElementContract.text, "tall")
        try await window.close()
    }

    func testEachSingleAxisWaitsForItsOwnDimension() async throws {
        let room = TestLayout(size: Size(width: 480, height: 300))
        let window = try await TestWindow(configuration: .init(layout: room)) {
            ZStack {
                Grid {
                    Adaptive(byWidth: Thresholds(0).from(100, 1)) { _ in
                        Text("Width").accessibilityIdentifier("width")
                    }
                    Rectangle().gridColumn(1)
                }.columns(.automatic, .fill).rows(.fill)
                Grid {
                    Adaptive(byHeight: Thresholds(0).from(100, 1)) { _ in
                        Text("Height").accessibilityIdentifier("height")
                    }
                    Rectangle().gridRow(1)
                }.columns(.fill).rows(.automatic, .fill)
            }
        }
        XCTAssertEqual(try window.count("width"), 0)
        XCTAssertEqual(try window.count("height"), 0)
        #if DEBUG
        let messages = try [window.expectComplaint(.emptyViewport), window.expectComplaint(.emptyViewport)].map(\.message)
        XCTAssertTrue(messages.contains { $0.contains("positive width") && $0.contains("byHeight:") })
        XCTAssertTrue(messages.contains { $0.contains("positive height") && $0.contains("byWidth:") })
        #else
        XCTAssertTrue(window.complaints.isEmpty)
        #endif
        try await window.close()
    }

    func testMissingRequiredDimensionWaitsAndExplainsHowToRecover() async throws {
        let ready = State(wrappedValue: false)
        var calls = 0
        let layout = TestLayout(size: Size(width: 710, height: 360))
        let window = try await TestWindow(configuration: .init(layout: layout), motionLaw: .none) {
            Grid {
                Adaptive { size in
                    calls += 1
                    return size.height <= 470
                } content: { short in
                    Text(short ? "short" : "tall").accessibilityIdentifier("result")
                }
                Rectangle().gridRow(1)
            }.columns(.fill).rows(ready.wrappedValue ? .fixed(60) : .automatic, .fill)
        }
        try await window.resize(to: Size(width: 690, height: 360))
        XCTAssertEqual(calls, 0)
        XCTAssertEqual(try window.count("result"), 0)
        #if DEBUG
        let warning = try window.expectComplaint(.emptyViewport)
        XCTAssertTrue(warning.message.contains("height"))
        XCTAssertTrue(warning.message.contains("byWidth:"))
        XCTAssertEqual(window.complaints.count, 1)
        #else
        XCTAssertTrue(window.complaints.isEmpty)
        #endif
        ready.wrappedValue = true
        try await window.flush()
        try window.element("result").expect(TextElementContract.text, "short")
        try await window.close()
    }

    func testBothDimensionsSelectOnlyOnCrossing() async throws {
        enum Form { case short, normal }
        var builds = 0
        func content(_ form: Form) -> some View {
            builds += 1
            return Text(form == .short ? "short" : "normal").accessibilityIdentifier("choice")
        }
        let room = TestLayout(size: Size(width: 580, height: 470))
        let window = try await TestWindow(configuration: .init(layout: room)) {
            Adaptive { size in
                if size.width >= 580 && size.height <= 470 { return Form.short }
                return Form.normal
            } content: { form in
                content(form)
            }
        }
        let choice = try window.element("choice")
        let generation = try choice.presentation().generation
        try choice.expect(TextElementContract.text, "short")
        let initial = builds
        try await window.resize(to: Size(width: 710, height: 365))
        XCTAssertEqual(builds, initial)
        try await window.resize(to: Size(width: 710, height: 471))
        try choice.expect(TextElementContract.text, "normal")
        try await window.resize(to: Size(width: 579, height: 260))
        try choice.expect(TextElementContract.text, "normal")
        XCTAssertEqual(try choice.presentation().generation, generation)
        try await window.close()
    }

    func testTracksAndCellsSeeTheSameInnerWidthWithoutRebuilding() async throws {
        let row = Thresholds(false).from(480, true)
        let room = TestLayout(size: Size(width: 499, height: 100))
        let window = try await TestWindow(configuration: .init(layout: room), motionLaw: .none) {
            Grid {
                Rectangle().fill(.red)
                Rectangle().fill(.blue).accessibilityIdentifier("second")
                    .gridRow(byWidth: row.map { $0 ? 0 : 1 })
                    .gridColumn(byWidth: row.map { $0 ? 1 : 0 })
            }
            .columns(byWidth: row.map { [.fill(count: $0 ? 2 : 1)] })
            .rows(byWidth: row.map { [.fill(count: $0 ? 1 : 2)] })
            .padding(10)
        }
        let second = try window.element("second")
        let generation = try second.presentation().generation
        XCTAssertEqual(try second.frame(), Rect(x: 10, y: 50, width: 479, height: 40))
        try await window.resize(to: Size(width: 500, height: 100))
        XCTAssertEqual(try second.frame(), Rect(x: 250, y: 10, width: 240, height: 80))
        XCTAssertEqual(try second.presentation().generation, generation)
        try await window.close()
    }

    func testChangingTheRuleAndCrossingAThresholdKeepTheChild() async throws {
        let limit = State(wrappedValue: 400.0)
        let room = TestLayout(size: Size(width: 399, height: 100))
        var builds = 0
        func title(_ wide: Bool) -> some View {
            builds += 1
            return Text(wide ? "wide" : "small").accessibilityIdentifier("title")
        }
        let window = try await TestWindow(configuration: .init(layout: room), motionLaw: .none) {
            Adaptive(byWidth: Thresholds(false).from(limit.wrappedValue, true)) { wide in title(wide) }
        }
        let view = try window.element("title")
        let generation = try view.presentation().generation
        try view.expect(TextElementContract.text, "small")
        let initial = builds
        try await window.resize(to: Size(width: 370, height: 100))
        XCTAssertEqual(builds, initial)
        limit.wrappedValue = 370
        try await window.flush()
        try view.expect(TextElementContract.text, "wide")
        try await window.resize(to: Size(width: 350, height: 100))
        try view.expect(TextElementContract.text, "small")
        XCTAssertEqual(try view.presentation().generation, generation)
        try await window.close()
    }
}
