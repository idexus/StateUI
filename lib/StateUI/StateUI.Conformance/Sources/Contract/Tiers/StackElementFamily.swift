// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `StackElementContract` on a host: a stack keeps its children the spacing apart the tree says, and the spacing the
/// tree changes it to - each case made for every stack.
@_spi(Host) public enum StackElementFamily: ConformanceFamily {
    public static let name = "StackElement"

    public static var cases: [ConformanceCase] {
        Specimens.wearing(StackElementContract.self).flatMap { element in
            [spaced(element), MemberCases.holds(StackElementContract.spacing, on: element, 4, then: 12)]
        } + wrappingCases
    }

    /// A stack's children stand the spacing apart.
    @MainActor
    static func spaced(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).keepsItsChildrenItsSpacingApart", proves: [
            VerdictSubject(StackElementContract.spacing, on: element),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let wide = State(wrappedValue: false)
            let second = Received<[Double]>()
            s.start {
                VStack {
                    Stack(.horizontal) {
                        Rectangle()
                            .fill(.red)
                            .width(20)
                            .height(20)
                        Rectangle()
                            .fill(.blue)
                            .width(20)
                            .height(20)
                            .onEvent(ViewContract.layoutFrameChanged) { second.values.append($0) }
                    }
                    .spacing(wide.wrappedValue ? 20 : 10)
                    Button("Wider").onClicked { wide.wrappedValue = true }.id("change")
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }
            s.settle { second.values.last.map(ViewFrameReport.place)?[0] == 30 }
            s.expect(second.values.last.map(ViewFrameReport.place)?[0], 30, "the first's 20 and the spacing's 10 on")

            try s.perform(.activate, on: s.element("change"))
            s.settle { second.values.last.map(ViewFrameReport.place)?[0] == 40 }
            s.expect(second.values.last.map(ViewFrameReport.place)?[0], 40, "the spacing the tree changed it to")
        }
    }
}
