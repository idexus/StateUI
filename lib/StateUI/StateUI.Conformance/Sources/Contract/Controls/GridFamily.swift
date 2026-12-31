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
            ConformanceCase("aSingleAxisChoosesContentBeforeTheOtherAxisIsMeasured", proves: [
                VerdictSubject(GridContract.columns), VerdictSubject(GridContract.rows),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let full = State(wrappedValue: true)
                let row = Received<[Double]>()
                let column = Received<[Double]>()
                s.start(reducesMotion: true) {
                    VStack {
                        Grid {
                            Adaptive(byWidth: Thresholds(20.0).from(200, 36)) { height in
                                Rectangle().height(height).hearsLayoutFrame { row.values.append($0) }
                            }
                            Rectangle().gridRow(1)
                        }
                        .columns(.fill).rows(.automatic, .fill)
                        .width(full.wrappedValue ? 200 : 180).height(80)
                        Grid {
                            Adaptive(byHeight: Thresholds(40.0).from(100, 76)) { width in
                                Rectangle().width(width).hearsLayoutFrame { column.values.append($0) }
                            }
                            Rectangle().gridColumn(1)
                        }
                        .columns(.automatic, .fill).rows(.fill)
                        .width(200).height(full.wrappedValue ? 100 : 80)
                        Button("Change size") { full.wrappedValue.toggle() }.id("toggle")
                    }
                }
                @MainActor func check(_ rowSize: [Double], _ columnSize: [Double]) {
                    s.settle { row.values.last.map(ViewFrameReport.size) == rowSize
                        && column.values.last.map(ViewFrameReport.size) == columnSize }
                    s.expect(row.values.last.map(ViewFrameReport.size), rowSize)
                    s.expect(column.values.last.map(ViewFrameReport.size), columnSize)
                }
                check([200, 36], [76, 100])
                try s.perform(.activate, on: s.element("toggle"))
                check([180, 20], [40, 80])
                try s.perform(.activate, on: s.element("toggle"))
                check([200, 36], [76, 100])
            },
            ConformanceCase("localHeightChoosesTheGridInsideAnAdaptiveView", proves: [
                VerdictSubject(GridContract.columns), VerdictSubject(GridContract.rows),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let low = State(wrappedValue: false)
                let second = Received<[Double]>()
                s.start(reducesMotion: true) {
                    VStack {
                        Adaptive { size in
                            size.width >= 160 && size.height <= 90
                        } content: { beside in
                            Grid {
                                Rectangle().fill(.red)
                                Rectangle().fill(.blue)
                                    .gridRow(beside ? 0 : 1)
                                    .gridColumn(beside ? 1 : 0)
                                    .hearsLayoutFrame { second.values.append($0) }
                            }
                            .columns(.fill(count: beside ? 2 : 1))
                            .rows(.fill(count: beside ? 1 : 2))
                        }
                        .width(180).height(low.wrappedValue ? 80 : 120)
                        Button("Change height") { low.wrappedValue.toggle() }.id("resize")
                    }
                }
                s.settle { second.values.last.map(ViewFrameReport.place) == [0, 60, 180, 60] }
                s.expect(second.values.last.map(ViewFrameReport.place), [0, 60, 180, 60])
                try s.perform(.activate, on: s.element("resize"))
                s.settle { second.values.last.map(ViewFrameReport.place) == [90, 0, 90, 80] }
                s.expect(second.values.last.map(ViewFrameReport.place), [90, 0, 90, 80])
                try s.perform(.activate, on: s.element("resize"))
                s.settle { second.values.last.map(ViewFrameReport.place) == [0, 60, 180, 60] }
                s.expect(second.values.last.map(ViewFrameReport.place), [0, 60, 180, 60])
            },
            ConformanceCase("aGridChoosesItsTracksAndCellsAtTheSameWidth", proves: [
                VerdictSubject(GridContract.columns), VerdictSubject(GridContract.rows),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let wide = State(wrappedValue: false)
                let second = Received<[Double]>()
                let row = Thresholds(false).from(160, true)
                s.start {
                    VStack {
                        Grid {
                            Rectangle().fill(.red)
                            Rectangle().fill(.blue)
                                .gridRow(byWidth: row.map { $0 ? 0 : 1 })
                                .gridColumn(byWidth: row.map { $0 ? 1 : 0 })
                                .hearsLayoutFrame { second.values.append($0) }
                        }
                        .columns(byWidth: row.map { [.fill(count: $0 ? 2 : 1)] })
                        .rows(byWidth: row.map { [.fill(count: $0 ? 1 : 2)] })
                        .padding(10).width(wide.wrappedValue ? 180 : 160).height(100)
                        .motionLaw(.none)
                        Button("Widen") { wide.wrappedValue = true }.id("widen")
                    }
                }
                s.settle { second.values.last.map(ViewFrameReport.place) == [10, 50, 140, 40] }
                try s.perform(.activate, on: s.element("widen"))
                s.settle { second.values.last.map(ViewFrameReport.place) == [90, 10, 80, 80] }
                s.expect(second.values.last.map(ViewFrameReport.place), [90, 10, 80, 80], "the second column at the threshold")
            },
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
                                .alignment(horizontal: .start)
                                .hearsLayoutFrame { a.values.append($0) }
                            Rectangle()
                                .fill(.green)
                                .height(20)
                                .gridColumn(1)
                                .hearsLayoutFrame { b.values.append($0) }
                            Rectangle()
                                .fill(.blue)
                                .width(30)
                                .height(40)
                                .gridRow(1)
                                .gridColumnSpan(2)
                                .alignment(horizontal: .end)
                                .hearsLayoutFrame { c.values.append($0) }
                        }
                        .columns(.fixed(100), .fill)
                        .rows(.automatic, .automatic)
                        .rowSpacing(10)
                        .columnSpacing(5)
                        .padding(10)
                        .width(300)
                    }
                    .alignment(horizontal: .start, vertical: .top)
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
                                .hearsLayoutFrame { box.values.append($0) }
                            Rectangle()
                                .fill(.blue)
                                .height(20)
                                .gridRow(2)
                        }
                        .rows(.automatic, .fill, .automatic)
                        .width(100)
                        .height(200)
                    }
                    .alignment(horizontal: .start, vertical: .top)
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
                                .hearsLayoutFrame { box.values.append($0) }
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
                    .alignment(horizontal: .start, vertical: .top)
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
                                .hearsLayoutFrame { box.values.append($0) }
                        }
                        .columns(.fixed(20), .fixed(20))
                        .rows(.automatic, .automatic)
                        .columnSpacing(wide.wrappedValue ? 15 : 5)
                        .rowSpacing(wide.wrappedValue ? 25 : 5)
                        Button("Wider") { wide.wrappedValue = true }.id("change")
                    }
                    .alignment(horizontal: .start, vertical: .top)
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
                                .hearsLayoutFrame { box.values.append($0) }
                        }
                        .columns(.fixed(wide.wrappedValue ? 60 : 30), .fixed(20))
                        .rows(.fixed(wide.wrappedValue ? 50 : 10), .fixed(20))
                        Button("Wider") { wide.wrappedValue = true }.id("change")
                    }
                    .alignment(horizontal: .start, vertical: .top)
                }
                s.settle { box.values.last.map(ViewFrameReport.place) == [30, 10, 20, 20] }

                try s.perform(.activate, on: s.element("change"))
                s.settle { box.values.last.map(ViewFrameReport.place) == [60, 50, 20, 20] }
                s.expect(box.values.last.map(ViewFrameReport.place), [60, 50, 20, 20])
            },
        ]
    }
}
