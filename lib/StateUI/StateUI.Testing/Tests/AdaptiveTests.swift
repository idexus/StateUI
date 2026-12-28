// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import StateUITesting
import XCTest

@MainActor
final class AdaptiveTests: XCTestCase {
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
        let row = ByWidth(false).from(480, true)
        let room = TestLayout(size: Size(width: 499, height: 100))
        let window = try await TestWindow(configuration: .init(layout: room), motionLaw: .none) {
            Grid {
                Rectangle().fill(.red)
                Rectangle().fill(.blue).accessibilityIdentifier("second")
                    .gridRow(row.map { $0 ? 0 : 1 })
                    .gridColumn(row.map { $0 ? 1 : 0 })
            }
            .columns(row.map { [.fill(count: $0 ? 2 : 1)] })
            .rows(row.map { [.fill(count: $0 ? 1 : 2)] })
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
            Adaptive(by: ByWidth(false).from(limit.wrappedValue, true)) { wide in title(wide) }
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
