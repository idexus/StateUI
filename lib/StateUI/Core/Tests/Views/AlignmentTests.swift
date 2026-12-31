// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// `alignment(horizontal:vertical:)`: each label writes its own axis alone, a value or a state, and the axis it does
/// not name keeps where it sits; a source overloaded on its return type keeps the state it answers.
@MainActor
final class AlignmentTests: XCTestCase {
    private struct Chosen: View {
        let side: Binding<HorizontalAlignment>
        let height: Binding<VerticalAlignment>
        let pair: Bool
        var body: some View {
            if pair {
                Text("Probe").alignment(horizontal: current(), vertical: currentHeight())
            } else {
                Text("Probe").alignment(horizontal: current())
            }
        }
        private func current(_ fallback: Int = 0) -> HorizontalAlignment { .end }
        private func current() -> Binding<HorizontalAlignment> { side }
        private func currentHeight(_ fallback: Int = 0) -> VerticalAlignment { .bottom }
        private func currentHeight() -> Binding<VerticalAlignment> { height }
    }

    private func channels(_ patch: HostPatch) -> [String] {
        guard case .replace(let ties, _)? = patch.driven else { return [] }
        return ties.keys.map(\.name).sorted()
    }

    private func text(_ view: some View) -> HostPatch {
        Renders().render(Node.page(VStack { view })).subtree.first { $0.type == .text }!
    }

    func testEveryFormWritesItsAxesAlone() {
        let h = State(wrappedValue: HorizontalAlignment.end)
        let v = State(wrappedValue: VerticalAlignment.bottom)
        let hk = ViewContract.horizontalAlignment.token, vk = ViewContract.verticalAlignment.token
        let forms: [(String, HostPatch, [String], [PropertyKey: MemberValue])] = [
            ("h", text(Text("A").alignment(horizontal: .end)), [], [hk: HorizontalAlignment.end.memberValue]),
            ("v", text(Text("A").alignment(vertical: .top)), [], [vk: VerticalAlignment.top.memberValue]),
            ("hv", text(Text("A").alignment(horizontal: .center, vertical: .center)), [],
             [hk: HorizontalAlignment.center.memberValue, vk: VerticalAlignment.center.memberValue]),
            ("$h", text(Text("A").alignment(horizontal: h.projectedValue)), ["View.horizontalAlignment"], [:]),
            ("$v", text(Text("A").alignment(vertical: v.projectedValue)), ["View.verticalAlignment"], [:]),
            ("$h v", text(Text("A").alignment(horizontal: h.projectedValue, vertical: .top)), ["View.horizontalAlignment"],
             [vk: VerticalAlignment.top.memberValue]),
            ("h $v", text(Text("A").alignment(horizontal: .start, vertical: v.projectedValue)), ["View.verticalAlignment"],
             [hk: HorizontalAlignment.start.memberValue]),
            ("$h $v", text(Text("A").alignment(horizontal: h.projectedValue, vertical: v.projectedValue)),
             ["View.horizontalAlignment", "View.verticalAlignment"], [:]),
        ]
        for (name, patch, ties, values) in forms {
            XCTAssertEqual(channels(patch), ties, name)
            XCTAssertEqual(patch.properties.filter { $0.key == hk || $0.key == vk }, values, name)
        }
    }

    func testAnAxisWrittenAgainTakesTheLastAndTheOtherStands() {
        let v = State(wrappedValue: VerticalAlignment.bottom)
        let patch = text(Text("A").alignment(vertical: v.projectedValue).alignment(horizontal: .end).alignment(horizontal: .start))
        XCTAssertEqual(patch.properties[ViewContract.horizontalAlignment.token], HorizontalAlignment.start.memberValue)
        XCTAssertEqual(channels(patch), ["View.verticalAlignment"])
        let replaced = text(Text("A").alignment(vertical: v.projectedValue).alignment(vertical: .top))
        XCTAssertEqual(channels(replaced), [], "a value after a state takes the axis")
        XCTAssertEqual(replaced.properties[ViewContract.verticalAlignment.token], VerticalAlignment.top.memberValue)
    }

    func testASourceOverloadedOnItsReturnStaysBound() {
        let h = State(wrappedValue: HorizontalAlignment.center)
        let v = State(wrappedValue: VerticalAlignment.center)
        let single = text(Chosen(side: h.projectedValue, height: v.projectedValue, pair: false))
        let pair = text(Chosen(side: h.projectedValue, height: v.projectedValue, pair: true))
        XCTAssertEqual(channels(single), ["View.horizontalAlignment"])
        XCTAssertEqual(channels(pair), ["View.horizontalAlignment", "View.verticalAlignment"])
    }

    func testRawValuesKeepTheirNumbers() {
        XCTAssertEqual([HorizontalAlignment.start, .center, .end, .fill].map(\.rawValue), [0, 1, 2, 3])
        XCTAssertEqual([VerticalAlignment.top, .center, .bottom, .fill, .firstBaseline].map(\.rawValue), [0, 1, 2, 3, 4])
    }

    func testAStyleTakesValues() {
        let sheet = StyleSheet { Style<Text>().alignment(horizontal: .center, vertical: .bottom) }
        let patch = Renders().render(Node.page(VStack { Text("A") }), styles: sheet).subtree.first { $0.type == .text }!
        XCTAssertEqual(patch.properties[ViewContract.verticalAlignment.token], VerticalAlignment.bottom.memberValue)
    }
}
