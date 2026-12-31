// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import StateUITesting
import XCTest

@MainActor
final class CanvasProgramTests: XCTestCase {
    func testDrawingCannotPostValuesOrTransformsToAnOwnerFieldOrIndex() async throws {
        struct Record: Sendable { var count = 0 }
        let count = State(wrappedValue: 0)
        let model = State(wrappedValue: Record())
        let list = State(wrappedValue: [0])
        let sinks = [count.projectedValue, model.projectedValue.count, list.projectedValue[0]]
        let width = State(wrappedValue: 2.0)
        func paint(_ value: Double) -> DrawCommand {
            for target in sinks {
                target.post(17)
                target.post { $0 + 1 }
            }
            return Draw.lineWidth(value)
        }
        let window = try await TestWindow(configuration: .init(layout: TestLayout(size: Size(width: 80, height: 80))),
                                          motionLaw: .none) {
            Canvas(sampling: width.projectedValue) { _, sample in paint(sample.value) }.accessibilityIdentifier("plot")
        }
        try window.element("plot").expect(CanvasContract.drawing, [Draw.lineWidth(2)])
        try await window.flush()
        XCTAssertEqual(sinks.map(\.wrappedValue), [0, 0, 0])
        XCTAssertEqual(window.complaints.count, 6)
        for _ in 0..<6 { try window.expectComplaint(.stateWriteRefused) }
        try await window.resize(to: Size(width: 120, height: 80))
        XCTAssertEqual(window.complaints.count, 12)
        XCTAssertEqual(sinks.map(\.wrappedValue), [0, 0, 0])
        for _ in 0..<6 { try window.expectComplaint(.stateWriteRefused) }
        for target in sinks { target.post(4) }
        try await window.flush()
        XCTAssertEqual(sinks.map(\.wrappedValue), [4, 4, 4])
        try await window.close()
    }

    func testSizeComesFromTheCanvasAndRedrawingNeverMovesTheView() async throws {
        let room = TestLayout(size: Size(width: 200, height: 100))
        let window = try await TestWindow(configuration: .init(layout: room)) {
            Canvas { size in
                Draw.fillRectangle(x: 0, y: 0, width: size.width, height: size.height)
            }
            .height(42).scale(2).accessibilityIdentifier("plot")
        }
        let canvas = try window.element("plot")
        let generation = try canvas.presentation().generation
        try canvas.expect(CanvasContract.drawing, [Draw.fillRectangle(x: 0, y: 0, width: 200, height: 42)])
        try await window.resize(to: Size(width: 93, height: 120))
        try canvas.expect(CanvasContract.drawing, [Draw.fillRectangle(x: 0, y: 0, width: 93, height: 42)])
        XCTAssertEqual(try canvas.presentation().generation, generation)
        try await window.close()
    }

    private final class Counts {
        var builds = 0
        var samples: [(MotionSample<Double>, MotionSample<Point>, MotionSample<Double>)] = []
    }

    func testCanvasIsAConsumerAndSamplesOneFrameWithoutRebuilding() async throws {
        let x = State(wrappedValue: 0.0)
        let point = State(wrappedValue: Point(x: 3, y: 4))
        let clock = TestClock()
        let counts = Counts()
        let room = TestLayout(size: Size(width: 200, height: 100))
        func record(_ first: MotionSample<Double>, _ pair: MotionSample<Point>, _ last: MotionSample<Double>) -> Double {
            counts.samples.append((first, pair, last))
            return first.value
        }
        func build() -> some View {
            counts.builds += 1
            return Canvas(sampling: x.projectedValue, point.projectedValue, x.projectedValue) { size, a, b, c in
                let value = record(a, b, c)
                Draw.fillRectangle(x: b.value.x, y: b.value.y, width: value * size.width, height: 10)
            }
            .accessibilityIdentifier("plot")
            .motionLaw(.eased(.milliseconds(560), curve: .linear), for: x.projectedValue)
        }
        let window = try await TestWindow(configuration: .init(layout: room), clock: clock) { build() }
        let canvas = try window.element("plot")
        let builds = counts.builds
        XCTAssertNotNil(x.projectedValue.motionChannel)
        x.wrappedValue = 1
        try await window.flush()
        try await clock.advance(by: .milliseconds(280), step: .milliseconds(40))
        try canvas.expect(CanvasContract.drawing, [Draw.fillRectangle(x: 3, y: 4, width: 100, height: 10)])
        let sample = try XCTUnwrap(counts.samples.last)
        XCTAssertEqual(sample.0, sample.2)
        XCTAssertEqual(sample.0.time, sample.1.time)
        XCTAssertEqual(sample.0.destination, 1)
        XCTAssertEqual(counts.builds, builds)
        try await window.resize(to: Size(width: 128, height: 100))
        try canvas.expect(CanvasContract.drawing, [Draw.fillRectangle(x: 3, y: 4, width: 64, height: 10)])
        try await clock.advance(by: .milliseconds(280), step: .milliseconds(40))
        try canvas.expect(CanvasContract.drawing, [Draw.fillRectangle(x: 3, y: 4, width: 128, height: 10)])
        let settled = counts.samples.count
        try await clock.advance(by: .seconds(1))
        XCTAssertEqual(counts.samples.count, settled)
        try await window.close()
        XCTAssertNil(x.projectedValue.motionChannel)
    }

    func testValueAnimatesBeforeProjectionAndKeepsItsDeadline() async throws {
        let input = State(wrappedValue: 0.0)
        let clock = TestClock()
        let room = TestLayout(size: Size(width: 200, height: 100))
        let window = try await TestWindow(configuration: .init(layout: room), clock: clock) {
            Canvas(value: input.wrappedValue) { size, value in
                Draw.fillRectangle(x: 0, y: 0, width: size.width * value * value, height: 20)
            }
            .accessibilityIdentifier("plot").motionLaw(.eased(.milliseconds(560), curve: .linear))
        }
        let plot = try window.element("plot")
        input.wrappedValue = 1
        try await window.flush()
        try await clock.advance(by: .milliseconds(280), step: .milliseconds(40))
        try plot.expect(CanvasContract.drawing, [Draw.fillRectangle(x: 0, y: 0, width: 50, height: 20)])
        try await window.resize(to: Size(width: 128, height: 100))
        try plot.expect(CanvasContract.drawing, [Draw.fillRectangle(x: 0, y: 0, width: 32, height: 20)])
        try await clock.advance(by: .milliseconds(280), step: .milliseconds(40))
        try plot.expect(CanvasContract.drawing, [Draw.fillRectangle(x: 0, y: 0, width: 128, height: 20)])
        try await window.close()
    }

    func testSampleAndValueDrawTheSameFramesThroughResizeAndRetargeting() async throws {
        let initial = try XCTUnwrap(MotionVector<2>([2, 8]))
        let series = State(wrappedValue: initial)
        let clock = TestClock()
        let room = TestLayout(size: Size(width: 512, height: 88))
        let law = MotionLaw.eased(.milliseconds(560), curve: .sineInOut)
        func bar(_ size: Size, _ value: MotionVector<2>) -> DrawCommand {
            let a = value.values[0], b = value.values[1]
            return Draw.fillRectangle(x: 0, y: 0, width: size.width * a / (a + b), height: size.height)
        }
        let window = try await TestWindow(configuration: .init(layout: room), motionLaw: .none, clock: clock) {
            ZStack {
                Canvas(sampling: series.projectedValue) { size, position in bar(size, position.value) }
                    .accessibilityIdentifier("sample")
                Canvas(value: series.wrappedValue) { size, value in bar(size, value) }
                    .accessibilityIdentifier("value").motionLaw(law)
            }
            .motionLaw(law, for: series.projectedValue)
        }
        let sampled = try window.element("sample")
        let described = try window.element("value")
        series.wrappedValue = try XCTUnwrap(MotionVector<2>([9, 3]))
        try await window.flush()
        for frame in 1...41 {
            try await clock.advance(by: .milliseconds(20), step: .milliseconds(20))
            if frame == 13 {
                series.wrappedValue = try XCTUnwrap(MotionVector<2>([6, 2]))
                try await window.flush()
            }
            if frame == 14 { try await window.resize(to: Size(width: 384, height: 88)) }
            let drawing = try XCTUnwrap(sampled.value(CanvasContract.drawing))
            XCTAssertEqual(try described.value(CanvasContract.drawing), drawing, "frame \(frame)")
        }
        try sampled.expect(CanvasContract.drawing, [Draw.fillRectangle(x: 0, y: 0, width: 288, height: 88)])
        try await window.close()
    }

    func testChangingTheInputTypeEndsTravelEvenWithIdenticalTargetNumbers() async throws {
        let target = State(wrappedValue: Point.zero)
        let useVector = State(wrappedValue: false)
        let clock = TestClock()
        func picture(_ point: Point, asVector: Bool) -> Canvas {
            if asVector {
                return Canvas(value: MotionVector<2>([point.x, point.y])!) { _, v in Draw.lineWidth(v.values[0]) }
            }
            return Canvas(value: point) { _, p in Draw.lineWidth(p.x) }
        }
        let room = TestLayout(size: Size(width: 100, height: 50))
        let window = try await TestWindow(configuration: .init(layout: room), clock: clock) {
            picture(target.wrappedValue, asVector: useVector.wrappedValue)
                .motionLaw(.eased(.milliseconds(400), curve: .linear)).accessibilityIdentifier("plot")
        }
        let plot = try window.element("plot")
        target.wrappedValue = Point(x: 10, y: 1)
        try await window.flush()
        try await clock.advance(by: .milliseconds(200), step: .milliseconds(40))
        try plot.expect(CanvasContract.drawing, [Draw.lineWidth(5)])
        useVector.wrappedValue = true
        try await window.flush()
        try plot.expect(CanvasContract.drawing, [Draw.lineWidth(10)])
        try await window.close()
    }

    func testAReplacedProgramReleasesTheModelItCaptured() async throws {
        final class Model { let width = 4.0 }
        weak var held: Model?
        let active = State(wrappedValue: true)
        func picture(_ active: Bool) -> Canvas {
            guard active else { return Canvas {} }
            let model = Model()
            held = model
            return Canvas { _ in Draw.lineWidth(model.width) }
        }
        let room = TestLayout(size: Size(width: 100, height: 50))
        let window = try await TestWindow(configuration: .init(layout: room)) {
            picture(active.wrappedValue).accessibilityIdentifier("plot")
        }
        let plot = try window.element("plot")
        try plot.expect(CanvasContract.drawing, [Draw.lineWidth(4)])
        XCTAssertNotNil(held)
        active.wrappedValue = false
        try await window.flush()
        try plot.expect(CanvasContract.drawing, [])
        XCTAssertNil(held)
        try await window.close()
    }

    func testRebindingAndReturningToAStaticDrawingDropTheOldConsumer() async throws {
        let a = State(wrappedValue: 3.0)
        let b = State(wrappedValue: 8.0)
        let mode = State(wrappedValue: 0)
        let room = TestLayout(size: Size(width: 80, height: 80))
        func picture(_ mode: Int) -> Canvas {
            if mode == 2 { return Canvas { Draw.lineWidth(5) } }
            return Canvas(sampling: mode == 0 ? a.projectedValue : b.projectedValue) { _, sample in
                Draw.lineWidth(sample.value)
            }
        }
        let window = try await TestWindow(configuration: .init(layout: room)) {
            picture(mode.wrappedValue).accessibilityIdentifier("figure")
        }
        let view = try window.element("figure")
        let generation = try view.presentation().generation
        try view.expect(CanvasContract.drawing, [Draw.lineWidth(3)])
        mode.wrappedValue = 1
        try await window.flush()
        XCTAssertNil(a.projectedValue.motionChannel)
        try view.expect(CanvasContract.drawing, [Draw.lineWidth(8)])
        mode.wrappedValue = 2
        try await window.flush()
        XCTAssertNil(b.projectedValue.motionChannel)
        try view.expect(CanvasContract.drawing, [Draw.lineWidth(5)])
        mode.wrappedValue = 0
        try await window.flush()
        try view.expect(CanvasContract.drawing, [Draw.lineWidth(3)])
        XCTAssertEqual(try view.presentation().generation, generation)
        try await window.close()
    }

    func testVectorAndConversionSampleTogetherAndDrawingCannotWriteState() async throws {
        let initial = try XCTUnwrap(MotionVector<2>([2, 4]))
        let series = State(wrappedValue: initial)
        let source = State(wrappedValue: 3.0)
        let bad = State(wrappedValue: 0)
        let room = TestLayout(size: Size(width: 80, height: 80))
        func attempt(_ width: Double) -> DrawCommand {
            bad.wrappedValue = 1
            return Draw.lineWidth(width)
        }
        let window = try await TestWindow(configuration: .init(layout: room), motionLaw: .none) {
            Canvas(sampling: series.projectedValue, source.projectedValue.convert { $0 * 2 }) { _, vector, scale in
                attempt(vector.value.values[1] * scale.value)
            }.accessibilityIdentifier("vector")
        }
        let view = try window.element("vector")
        try view.expect(CanvasContract.drawing, [Draw.lineWidth(24)])
        source.wrappedValue = 5
        try await window.flush()
        try view.expect(CanvasContract.drawing, [Draw.lineWidth(40)])
        XCTAssertEqual(bad.wrappedValue, 0)
        try window.expectComplaint(.stateWriteRefused)
        try window.expectComplaint(.stateWriteRefused)
        try await window.close()
    }
}
