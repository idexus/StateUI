// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `GridContract` on a host: each child stands in its cell - fixed, proportional and automatic tracks, the spacing
/// between them, a child spanning several - and moves when the tree changes a track or a spacing; StateUI's
/// arithmetic, alike on every host, read from the frames the children report.
@_spi(Host) public enum GridFamily: ConformanceFamily {
    public static let name = "Grid"

    public static var cases: [ConformanceCase] {
        [
            MemberCases.standsAlone("Grid"),
            localInset(list: false), localInset(list: true),
            ConformanceCase("eachChildStandsInItsCell", proves: [
                VerdictSubject(GridContract.columns), VerdictSubject(GridContract.rows),
                VerdictSubject(GridContract.columnSpacing), VerdictSubject(GridContract.rowSpacing),
            ]) { s in
                let (a, b, c) = (Received<[Double]>(), Received<[Double]>(), Received<[Double]>())
                s.start {
                    VStack {
                        Grid {
                            Rectangle()
                                .fill(.red)
                                .width(50)
                                .height(20)
                                .horizontalAlignment(.start)
                                .onEvent(ViewContract.layoutFrameChanged) { a.values.append($0) }
                            Rectangle()
                                .fill(.green)
                                .height(20)
                                .gridColumn(1)
                                .onEvent(ViewContract.layoutFrameChanged) { b.values.append($0) }
                            Rectangle()
                                .fill(.blue)
                                .width(30)
                                .height(40)
                                .gridRow(1)
                                .gridColumnSpan(2)
                                .horizontalAlignment(.end)
                                .onEvent(ViewContract.layoutFrameChanged) { c.values.append($0) }
                        }
                        .columns(.fixed(100), .fill)
                        .rows(.automatic, .automatic)
                        .rowSpacing(10)
                        .columnSpacing(5)
                        .padding(10)
                        .width(300)
                    }
                    .horizontalAlignment(.start)
                    .verticalAlignment(.start)
                }

                s.settle { c.values.last.map(ViewFrameReport.place) == [260, 40, 30, 40] }
                s.expect(a.values.last.map(ViewFrameReport.place), [10, 10, 50, 20], "a fixed column's start")
                s.expect(b.values.last.map(ViewFrameReport.place), [115, 10, 175, 20], "the rest, past the spacing")
                s.expect(c.values.last.map(ViewFrameReport.place), [260, 40, 30, 40], "across both, a row and its spacing down")
            },
            ConformanceCase("aProportionalRowTakesWhatTheOthersLeave", proves: [
                VerdictSubject(GridContract.rows),
            ]) { s in
                let box = Received<[Double]>()
                s.start {
                    VStack {
                        Grid {
                            Rectangle()
                                .fill(.red)
                                .height(30)
                            Rectangle()
                                .fill(.green)
                                .gridRow(1)
                                .onEvent(ViewContract.layoutFrameChanged) { box.values.append($0) }
                            Rectangle()
                                .fill(.blue)
                                .height(20)
                                .gridRow(2)
                        }
                        .rows(.automatic, .fill, .automatic)
                        .width(100)
                        .height(200)
                    }
                    .horizontalAlignment(.start)
                    .verticalAlignment(.start)
                }

                s.settle { box.values.last.map(ViewFrameReport.place) == [0, 30, 100, 150] }
                s.expect(box.values.last.map(ViewFrameReport.place), [0, 30, 100, 150])
            },
            ConformanceCase("aChildSpanningRowsStandsAcrossThemAndTheirSpacing", proves: [
                VerdictSubject(GridContract.rows), VerdictSubject(GridContract.rowSpacing), VerdictSubject(GridContract.columns),
            ]) { s in
                let box = Received<[Double]>()
                s.start {
                    VStack {
                        Grid {
                            Rectangle()
                                .fill(.red)
                                .gridRowSpan(2)
                                .onEvent(ViewContract.layoutFrameChanged) { box.values.append($0) }
                            Rectangle()
                                .fill(.green)
                                .height(20)
                                .gridColumn(1)
                            Rectangle()
                                .fill(.blue)
                                .height(30)
                                .gridRow(1)
                                .gridColumn(1)
                        }
                        .columns(.fixed(20), .fill)
                        .rows(.automatic, .automatic)
                        .rowSpacing(10)
                        .width(100)
                    }
                    .horizontalAlignment(.start)
                    .verticalAlignment(.start)
                }

                s.settle { box.values.last.map(ViewFrameReport.place) == [0, 0, 20, 60] }
                s.expect(box.values.last.map(ViewFrameReport.place), [0, 0, 20, 60])
            },
            ConformanceCase("aSpacingTheTreeChangesMovesTheCells", proves: [
                VerdictSubject(GridContract.columnSpacing), VerdictSubject(GridContract.rowSpacing),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let wide = State(wrappedValue: false)
                let box = Received<[Double]>()
                s.start {
                    VStack {
                        Grid {
                            Rectangle()
                                .fill(.red)
                                .width(20)
                                .height(20)
                            Rectangle()
                                .fill(.green)
                                .width(20)
                                .height(20)
                                .gridColumn(1)
                                .gridRow(1)
                                .onEvent(ViewContract.layoutFrameChanged) { box.values.append($0) }
                        }
                        .columns(.fixed(20), .fixed(20))
                        .rows(.automatic, .automatic)
                        .columnSpacing(wide.wrappedValue ? 15 : 5)
                        .rowSpacing(wide.wrappedValue ? 25 : 5)
                        Button("Wider") { wide.wrappedValue = true }.id("change")
                    }
                    .horizontalAlignment(.start)
                    .verticalAlignment(.start)
                }
                s.settle { box.values.last.map(ViewFrameReport.place) == [25, 25, 20, 20] }

                try s.perform(.activate, on: s.element("change"))
                s.settle { box.values.last.map(ViewFrameReport.place) == [35, 45, 20, 20] }
                s.expect(box.values.last.map(ViewFrameReport.place), [35, 45, 20, 20])
            },
            ConformanceCase("aTrackTheTreeChangesMovesTheCells", proves: [
                VerdictSubject(GridContract.columns), VerdictSubject(GridContract.rows),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let wide = State(wrappedValue: false)
                let box = Received<[Double]>()
                s.start {
                    VStack {
                        Grid {
                            Rectangle()
                                .fill(.red)
                            Rectangle()
                                .fill(.green)
                                .gridColumn(1)
                                .gridRow(1)
                                .onEvent(ViewContract.layoutFrameChanged) { box.values.append($0) }
                        }
                        .columns(.fixed(wide.wrappedValue ? 60 : 30), .fixed(20))
                        .rows(.fixed(wide.wrappedValue ? 50 : 10), .fixed(20))
                        Button("Wider") { wide.wrappedValue = true }.id("change")
                    }
                    .horizontalAlignment(.start)
                    .verticalAlignment(.start)
                }
                s.settle { box.values.last.map(ViewFrameReport.place) == [30, 10, 20, 20] }

                try s.perform(.activate, on: s.element("change"))
                s.settle { box.values.last.map(ViewFrameReport.place) == [60, 50, 20, 20] }
                s.expect(box.values.last.map(ViewFrameReport.place), [60, 50, 20, 20])
            },
        ]
    }
}
