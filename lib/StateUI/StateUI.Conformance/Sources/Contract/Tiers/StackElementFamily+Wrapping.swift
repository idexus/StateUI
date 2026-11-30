// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension StackElementFamily {
    @MainActor
    static var wrappingCases: [ConformanceCase] {
        [
            verticalLineSpacing,
            ConformanceCase("aRowThatWrapsGoesOnOntoFurtherLines", proves: [
                VerdictSubject(StackElementContract.wraps, on: StackContract.self),
                VerdictSubject(StackElementContract.lineSpacing, on: StackContract.self),
            ], needs: [
                VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
                VerdictSubject(ViewContract.layoutFrameChanged, on: RectangleContract.self),
            ]) { s in
                let step = State(wrappedValue: 0)
                let third = Received<[Double]>()
                s.start {
                    VStack {
                        HStack {
                            ForEach(0..<4) { index in
                                Rectangle()
                                    .fill(.blue)
                                    .width(60)
                                    .height(20)
                                    .onEvent(ViewContract.layoutFrameChanged) { if index == 2 { third.values.append($0) } }
                            }
                        }
                        .wraps(step.wrappedValue < 2)
                        .spacing(10)
                        .lineSpacing(step.wrappedValue == 0 ? 6 : 16)
                        .width(150)
                        Button("Next").onClicked { step.wrappedValue += 1 }.id("change")
                    }
                    .horizontalAlignment(.start)
                    .verticalAlignment(.start)
                }
                let place = { third.values.last.map(ViewFrameReport.place) }
                s.settle { place() == [0, 26, 60, 20] }
                s.expect(place(), [0, 26, 60, 20], "two on a line of 150, the third starting the next 6 below")

                try s.perform(.activate, on: s.element("change"))
                s.settle { place() == [0, 36, 60, 20] }
                s.expect(place(), [0, 36, 60, 20], "the lines the spacing the tree changed it to apart")

                try s.perform(.activate, on: s.element("change"))
                s.settle { place() == [140, 0, 60, 20] }
                s.expect(place(), [140, 0, 60, 20], "unwrapped, on one line past its room")
            },
            ConformanceCase("aWrappedRowsLinesStandWhereItsLineAlignmentSays", proves: [
                VerdictSubject(StackElementContract.lineAlignment, on: StackContract.self),
            ], needs: [
                VerdictSubject(StackElementContract.wraps, on: StackContract.self),
                VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
                VerdictSubject(ViewContract.layoutFrameChanged, on: RectangleContract.self),
            ]) { s in
                let alignment = State(wrappedValue: TextAlignment.center)
                let third = Received<[Double]>()
                s.start {
                    VStack {
                        HStack {
                            ForEach(0..<3) { index in
                                Rectangle()
                                    .fill(.blue)
                                    .width(60)
                                    .height(20)
                                    .onEvent(ViewContract.layoutFrameChanged) { if index == 2 { third.values.append($0) } }
                            }
                        }
                        .wraps(true)
                        .lineAlignment(alignment.wrappedValue)
                        .spacing(10)
                        .lineSpacing(6)
                        .width(150)
                        Button("End").onClicked { alignment.wrappedValue = .end }.id("end")
                    }
                    .horizontalAlignment(.start)
                    .verticalAlignment(.start)
                }
                let place = { third.values.last.map(ViewFrameReport.place) }
                s.settle { place() == [45, 26, 60, 20] }
                s.expect(place(), [45, 26, 60, 20], "the second line, one of 60 in 150, in the middle")

                try s.perform(.activate, on: s.element("end"))
                s.settle { place() == [90, 26, 60, 20] }
                s.expect(place(), [90, 26, 60, 20], "at the end")
            },
        ]
    }

    @MainActor
    private static var verticalLineSpacing: ConformanceCase {
        ConformanceCase("aColumnInheritsItsGapUntilTheLinesHaveTheirOwn", proves: [
            VerdictSubject(StackElementContract.wraps, on: StackContract.self),
            VerdictSubject(StackElementContract.spacing, on: StackContract.self),
            VerdictSubject(StackElementContract.lineSpacing, on: StackContract.self),
        ], needs: [
            VerdictSubject(ViewContract.layoutFrameChanged, on: RectangleContract.self),
            VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
        ]) { s in
            let gap = State(wrappedValue: 8.0)
            let lines = State(wrappedValue: 0.0)
            let overridesLines = State(wrappedValue: false)
            let third = Received<[Double]>()

            @MainActor func column() -> Stack {
                let stack = Stack(.vertical) {
                    Rectangle().width(40).height(20)
                    Rectangle().width(40).height(30)
                    Rectangle().width(40).height(12)
                        .onEvent(ViewContract.layoutFrameChanged) { third.values.append($0) }
                }
                .spacing(gap.projectedValue)
                .wraps(true)
                .height(58)
                .width(120)
                return overridesLines.wrappedValue ? stack.lineSpacing(lines.projectedValue) : stack
            }

            s.start {
                VStack {
                    column()
                    Button("Reduce spacing").onClicked { gap.wrappedValue = 4 }.id("reduce")
                    Button("Override").onClicked { overridesLines.wrappedValue = true }.id("override")
                    Button("Widen lines").onClicked { lines.wrappedValue = 12 }.id("widen")
                    Button("Inherit").onClicked { overridesLines.wrappedValue = false }.id("inherit")
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }
            @MainActor func expectThirdView(at x: Double, _ reason: String) {
                let expected = [x, 0, 40, 12]
                let place = { third.values.last.map(ViewFrameReport.place) }
                s.settle { place() == expected }
                s.expect(place(), expected, reason)
            }

            expectThirdView(at: 48, "the third view wraps and inherits the gap of eight")
            try s.perform(.activate, on: s.element("reduce"))
            expectThirdView(at: 44, "the columns follow their bound spacing")
            try s.perform(.activate, on: s.element("override"))
            expectThirdView(at: 40, "an explicit zero lets columns meet")
            try s.perform(.activate, on: s.element("widen"))
            expectThirdView(at: 52, "the bound line spacing now determines the column gap")
            try s.perform(.activate, on: s.element("inherit"))
            expectThirdView(at: 44, "removing the override restores the current spacing")
        }
    }
}
