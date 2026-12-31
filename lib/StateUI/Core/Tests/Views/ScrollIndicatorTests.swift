// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// `scrollIndicator(horizontal:vertical:)`: each label writes its own bar alone, a value or a state, and the bar it
/// does not name keeps what it holds.
@MainActor
final class ScrollIndicatorTests: XCTestCase {
    private let across = ScrollViewContract.horizontalScrollIndicator.token
    private let down = ScrollViewContract.verticalScrollIndicator.token

    func testEveryFormWritesItsBarsAlone() {
        let h = State(wrappedValue: ScrollIndicatorVisibility.visible)
        let v = State(wrappedValue: ScrollIndicatorVisibility.never)
        let never = ScrollIndicatorVisibility.never.memberValue, visible = ScrollIndicatorVisibility.visible.memberValue
        let forms: [(String, HostPatch, [String], [PropertyKey: MemberValue])] = [
            ("h", scroller(ScrollView().scrollIndicator(horizontal: .never)), [], [across: never]),
            ("v", scroller(ScrollView().scrollIndicator(vertical: .visible)), [], [down: visible]),
            ("h v", scroller(ScrollView().scrollIndicator(horizontal: .visible, vertical: .never)), [],
             [across: visible, down: never]),
            ("$h", scroller(ScrollView().scrollIndicator(horizontal: h.projectedValue)),
             ["ScrollView.horizontalScrollIndicator"], [:]),
            ("$v", scroller(ScrollView().scrollIndicator(vertical: v.projectedValue)),
             ["ScrollView.verticalScrollIndicator"], [:]),
            ("$h v", scroller(ScrollView().scrollIndicator(horizontal: h.projectedValue, vertical: .visible)),
             ["ScrollView.horizontalScrollIndicator"], [down: visible]),
            ("h $v", scroller(ScrollView().scrollIndicator(horizontal: .never, vertical: v.projectedValue)),
             ["ScrollView.verticalScrollIndicator"], [across: never]),
            ("$h $v", scroller(ScrollView().scrollIndicator(horizontal: h.projectedValue, vertical: v.projectedValue)),
             ["ScrollView.horizontalScrollIndicator", "ScrollView.verticalScrollIndicator"], [:]),
        ]

        for (name, patch, channels, values) in forms {
            XCTAssertEqual(Self.channels(of: patch), channels, name)
            XCTAssertEqual(patch.properties.filter { $0.key == across || $0.key == down }, values, name)
        }
    }

    /// A bar written again takes the last value; the other bar keeps its state.
    func testABarWrittenAgainTakesTheLastAndTheOtherStands() {
        let v = State(wrappedValue: ScrollIndicatorVisibility.never)
        let patch = scroller(ScrollView().scrollIndicator(vertical: v.projectedValue)
            .scrollIndicator(horizontal: .visible).scrollIndicator(horizontal: .never))

        XCTAssertEqual(patch.properties[across], ScrollIndicatorVisibility.never.memberValue)
        XCTAssertEqual(Self.channels(of: patch), ["ScrollView.verticalScrollIndicator"])
    }

    /// A style writes each bar's value, one label or both.
    func testAStyleWritesBothBars() {
        let sheet = StyleSheet { Style<ScrollView>().scrollIndicator(horizontal: .never, vertical: .visible) }
        let patch = Renders().render(Node.page(VStack { ScrollView() }), styles: sheet).subtree
            .first { $0.type == .scrollView }

        XCTAssertEqual(patch?.properties[across], ScrollIndicatorVisibility.never.memberValue)
        XCTAssertEqual(patch?.properties[down], ScrollIndicatorVisibility.visible.memberValue)
    }

    private func scroller(_ view: ScrollView) -> HostPatch {
        Renders().render(Node.page(VStack { view })).subtree.first { $0.type == .scrollView }!
    }

    private static func channels(of patch: HostPatch) -> [String] {
        guard case .replace(let ties, _)? = patch.driven else { return [] }
        return ties.keys.map(\.name).sorted()
    }
}
