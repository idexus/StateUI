// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `StackContract` on a host: a stack keeps its children the spacing apart the tree says, and the spacing the
/// tree changes it to - each case made for every stack.
@_spi(Host) public enum StackFamily: ConformanceFamily {
    public static let name = "Stack"

    public static var cases: [ConformanceCase] {
        Specimens.wearing(StackContract.self).flatMap { element in
            [spaced(element), MemberCases.holds(StackContract.spacing, on: element, 4, then: 12)]
        }
    }

    /// A stack's children stand the spacing apart.
    @MainActor
    static func spaced(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).keepsItsChildrenItsSpacingApart", proves: [
            VerdictSubject(StackContract.spacing, on: element),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let wide = State(wrappedValue: false)
            let second = Received<[Double]>()
            s.start {
                VStack {
                    Stacked.stack(element, spacing: wide.wrappedValue ? 20 : 10) {
                        [
                            Rectangle()
                                .fill(.red)
                                .width(20)
                                .height(20),
                            Rectangle()
                                .fill(.blue)
                                .width(20)
                                .height(20)
                                .onEvent(ViewContract.layoutFrameChanged) { second.values.append($0) },
                        ]
                    }
                    Button("Wider").onClicked { wide.wrappedValue = true }.id("change")
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }
            let along = element == "HStack" ? 0 : 1
            s.settle { second.values.last.map(ViewFrameReport.place)?[along] == 30 }
            s.expect(second.values.last.map(ViewFrameReport.place)?[along], 30, "the first's 20 and the spacing's 10 on")

            try s.perform(.activate, on: s.element("change"))
            s.settle { second.values.last.map(ViewFrameReport.place)?[along] == 40 }
            s.expect(second.values.last.map(ViewFrameReport.place)?[along], 40, "the spacing the tree changed it to")
        }
    }
}

/// A stack of each kind holding views, as a stack's cases need it.
@MainActor
enum Stacked {
    /// A stack of `element`'s kind, its children `spacing` apart.
    static func stack(_ element: String, spacing: Double, _ children: () -> [any View]) -> AnyView {
        let held = children()
        let stack: any View = element == "HStack" ? HStack { Beside(held) }.spacing(spacing) : VStack { Beside(held) }.spacing(spacing)
        return AnyView(stack)
    }
}
