// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A stack places the same children along its declared axis.
@_spi(Host) public enum StackFamily: ConformanceFamily {
    public static let name = "Stack"

    public static var cases: [ConformanceCase] {
        [MemberCases.standsAlone("Stack"), changingOrientation] + horizontalCases + verticalCases
    }

    @MainActor
    private static var changingOrientation: ConformanceCase {
        ConformanceCase("changingOrientationKeepsTheChildren", proves: [
            VerdictSubject(StackContract.self), VerdictSubject(StackContract.orientation),
        ], needs: [
            VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
            VerdictSubject(ViewContract.layoutFrameChanged, on: RectangleContract.self),
        ]) { s in
            let vertical = State(wrappedValue: false)
            let frames = Received<[Double]>()
            s.start {
                VStack {
                    Stack(vertical.wrappedValue ? .vertical : .horizontal) {
                        Rectangle().width(20).height(20)
                        Rectangle().width(20).height(20)
                            .onEvent(ViewContract.layoutFrameChanged) { frames.values.append($0) }
                            .id("cell")
                    }
                    .horizontalAlignment(.start)
                    .verticalAlignment(.start)
                    .id("stack")
                    Button("Rotate").onClicked { vertical.wrappedValue = true }.id("rotate")
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }
            let place = { frames.values.last.map(ViewFrameReport.place) }
            s.settle { place() == [20, 0, 20, 20] }
            s.expect(place(), [20, 0, 20, 20], "beside the first child")
            let cell = try s.element("cell")
            let stack = try s.element("stack")
            let cellControl = cell.native
            try s.perform(.activate, on: s.element("rotate"))
            s.settle { place() == [0, 20, 20, 20] }
            s.expect(place(), [0, 20, 20, 20], "below the first child")
            s.expect(try s.element("cell") === cell, true, "the same mounted child")
            s.expect(try s.element("stack") === stack, true, "the same mounted stack")
            s.expect(try s.element("cell").native === cellControl, true, "the child keeps its native element")
        }
    }
}
