// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
import XCTest

@MainActor
final class CanvasProgramPatchTests: XCTestCase {
    func testDrawingProgramsRemainPassiveInsideAControlButGesturesDoNot() throws {
        let share = State(wrappedValue: 0.5)
        let renders = Renders()
        let shown = renders.settled(VStack {
            Button("Forecast") {} content: {
                VStack {
                    Canvas { size in Draw.lineWidth(size.width) }.height(8)
                    Canvas(sampling: share.projectedValue) { _, sample in Draw.lineWidth(sample.value) }.height(8)
                    Canvas(value: 3.0) { _, value in Draw.lineWidth(value) }.height(8)
                    Canvas { size in Draw.lineWidth(size.height) }.onTapped {}
                }
            }
        }.node)
        let content = try XCTUnwrap(shown.subtree.first { $0.type == .controlContent })
        let canvases = content.subtree.filter { $0.type == .canvas }
        XCTAssertEqual(canvases.count, 3)
        XCTAssertTrue(canvases.allSatisfy { $0.canvas != nil })
    }

    func testSwitchingDrawingModesThroughSparseAndMergedDescriptions() {
        let renders = Renders()
        let fixed = Canvas { Draw.fillColor(.red) }.id("c").node
        let live = Canvas { size in Draw.lineWidth(size.width) }.id("c").node
        renders.render(fixed)
        let install = renders.render(live)
        guard case .replace = install.canvas else { return XCTFail("Missing drawing program") }
        XCTAssertEqual(install.clearedProperties, [.drawing])
        XCTAssertNil(renders.render(live).canvas)
        let change = renders.render(Canvas { size in Draw.lineWidth(size.height) }.id("c").node)
        XCTAssertFalse(change.isEmpty)
        guard case .replace = change.canvas else { return XCTFail("The function changed with the same room") }
        let clear = renders.render(fixed)
        guard case .clear = change.merging(clear).canvas else { return XCTFail("A cleared program survived") }
        guard case .replace = clear.merging(install).canvas else { return XCTFail("A new drawing program was lost") }
    }

    func testARepeatedAxisIsOneConsumerWithTwoOrderedArguments() throws {
        let axes = State(wrappedValue: Axes())
        let state = State(wrappedValue: 3.0)
        let renders = Renders()
        let patch = renders.render(Canvas(
            sampling: axes.projectedValue.y, state.projectedValue, axes.projectedValue.y
        ) { _, first, second, third in
            Draw.lineWidth(first.value + second.value + third.value)
        }.node)
        guard case .replace(let program) = patch.canvas,
              case .replace(let consumed) = patch.consumed else { return XCTFail("Missing consumers") }
        XCTAssertEqual(consumed.count, 2)
        XCTAssertEqual(consumed.map(\.state), consumed.map(\.state).sorted())
        XCTAssertEqual(program.inputs.map(\.lane), [1, nil, 1])
        XCTAssertEqual(program.inputs[0], program.inputs[2])
        XCTAssertNotEqual(program.inputs[0].state, program.inputs[1].state)
        XCTAssertEqual(axes.projectedValue.storage.channelImage()?.consumers, 1)
        let ended = renders.render(Canvas {}.node)
        guard case .replace(let none) = ended.consumed else { return XCTFail("No clear") }
        XCTAssertTrue(none.isEmpty)
    }

    func testAChangeOfValueTypeReplacesTheInputWithoutTravel() {
        let renders = Renders()
        renders.render(Canvas(value: Point.zero) { _, value in Draw.lineWidth(value.x) }.node)
        let pair = MotionVector<2>([3, 5])!
        let patch = renders.render(Canvas(value: pair) { _, value in Draw.lineWidth(value.values[0]) }.node)
        XCTAssertEqual(patch.properties[.input], .numbers([3, 5]))
        XCTAssertNil(patch.describedMotions[.input])

        let same = renders.render(Canvas(value: Point(x: 3, y: 5)) { _, value in Draw.lineWidth(value.x) }.node)
        XCTAssertEqual(same.properties[.input], .numbers([3, 5]))
        XCTAssertNil(same.describedMotions[.input])
    }
}

private struct Axes: LayoutParameters {
    var x = 1.0
    var y = 2.0
    static var axes: [WritableKeyPath<Axes, Double>] { [\.x, \.y] }
}
