// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// `textAlignment(horizontal:vertical:)`: each label writes its own axis of the text inside its box alone, a value or
/// a state, and the axis it does not name keeps where its lines sit. The height is a `Text`'s alone.
@MainActor
final class TextAlignmentTests: XCTestCase {
    private let across = TextAlignmentElementContract.horizontalTextAlignment.token
    private let down = TextContract.verticalTextAlignment.token

    func testEveryFormOfATextWritesItsAxesAlone() {
        let h = State(wrappedValue: TextAlignment.end)
        let v = State(wrappedValue: VerticalTextAlignment.bottom)
        let end = TextAlignment.end.memberValue, top = VerticalTextAlignment.top.memberValue
        let forms: [(String, HostPatch, [String], [PropertyKey: MemberValue])] = [
            ("h", text(Text("A").textAlignment(horizontal: .end)), [], [across: end]),
            ("v", text(Text("A").textAlignment(vertical: .top)), [], [down: top]),
            ("h v", text(Text("A").textAlignment(horizontal: .end, vertical: .top)), [], [across: end, down: top]),
            ("$h", text(Text("A").textAlignment(horizontal: h.projectedValue)),
             ["TextAlignmentElement.horizontalTextAlignment"], [:]),
            ("$v", text(Text("A").textAlignment(vertical: v.projectedValue)), ["Text.verticalTextAlignment"], [:]),
            ("$h v", text(Text("A").textAlignment(horizontal: h.projectedValue, vertical: .top)),
             ["TextAlignmentElement.horizontalTextAlignment"], [down: top]),
            ("h $v", text(Text("A").textAlignment(horizontal: .end, vertical: v.projectedValue)),
             ["Text.verticalTextAlignment"], [across: end]),
            ("$h $v", text(Text("A").textAlignment(horizontal: h.projectedValue, vertical: v.projectedValue)),
             ["Text.verticalTextAlignment", "TextAlignmentElement.horizontalTextAlignment"], [:]),
        ]

        for (name, patch, channels, values) in forms {
            XCTAssertEqual(Self.channels(of: patch), channels, name)
            XCTAssertEqual(patch.properties.filter { $0.key == across || $0.key == down }, values, name)
        }
    }

    /// A field takes the width alone, a value or a state.
    func testAFieldTakesTheWidth() {
        let h = State(wrappedValue: TextAlignment.center)
        let fixed = field(TextField("Name").textAlignment(horizontal: .end))
        let bound = field(TextField("Name").textAlignment(horizontal: h.projectedValue))

        XCTAssertEqual(fixed.properties[across], TextAlignment.end.memberValue)
        XCTAssertEqual(Self.channels(of: bound), ["TextAlignmentElement.horizontalTextAlignment"])
    }

    /// An axis written again takes the last value; the other keeps its state. A style writes both.
    func testAnAxisWrittenAgainTakesTheLastAndAStyleWritesBoth() {
        let v = State(wrappedValue: VerticalTextAlignment.bottom)
        let patch = text(Text("A").textAlignment(vertical: v.projectedValue)
            .textAlignment(horizontal: .center).textAlignment(horizontal: .start))
        XCTAssertEqual(patch.properties[across], TextAlignment.start.memberValue)
        XCTAssertEqual(Self.channels(of: patch), ["Text.verticalTextAlignment"])

        let sheet = StyleSheet { Style<Text>().textAlignment(horizontal: .center, vertical: .bottom) }
        let styled = Renders().render(Node.page(VStack { Text("A") }), styles: sheet).subtree.first { $0.type == .text }
        XCTAssertEqual(styled?.properties[down], VerticalTextAlignment.bottom.memberValue)
        XCTAssertEqual(styled?.properties[across], TextAlignment.center.memberValue)
    }

    /// The height keeps the numbers its values crossed as: the top, the center and the bottom were start, center and
    /// end.
    func testTheHeightKeepsItsNumbers() {
        XCTAssertEqual([VerticalTextAlignment.top, .center, .bottom].map(\.rawValue), [0, 1, 2])
        let drawn = Draw.text("A", x: 0, y: 0, width: 10, height: 10, verticalAlignment: .bottom)
        let leftOut = Draw.text("A", x: 0, y: 0, width: 10, height: 10)
        XCTAssertEqual(drawn, DrawCommand(.text, [.number(0), .number(0), .number(10), .number(10),
                                                   .enumeration(0), .enumeration(2), .string("A")]))
        XCTAssertEqual(leftOut, DrawCommand(.text, [.number(0), .number(0), .number(10), .number(10),
                                                     .enumeration(0), .enumeration(0), .string("A")]))
    }

    private func text(_ view: some View) -> HostPatch {
        Renders().render(Node.page(VStack { view })).subtree.first { $0.type == .text }!
    }

    private func field(_ view: some View) -> HostPatch {
        Renders().render(Node.page(VStack { view })).subtree.first { $0.type == .textField }!
    }

    private static func channels(of patch: HostPatch) -> [String] {
        guard case .replace(let ties, _)? = patch.driven else { return [] }
        return ties.keys.map(\.name).sorted()
    }
}
