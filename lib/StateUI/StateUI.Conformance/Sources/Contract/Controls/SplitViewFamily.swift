// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The same panels stand along either axis; each axis remembers the room a user gave its neighbors.
@_spi(Host) public enum SplitViewFamily: ConformanceFamily {
    public static let name = "SplitView"

    public static var cases: [ConformanceCase] {
        [MemberCases.standsAlone(name), changesAxis, remembersTheDrag]
    }

    @MainActor
    private static var changesAxis: ConformanceCase {
        ConformanceCase("theAxisAndDividerThicknessPlaceTheSamePanels", proves: [
            VerdictSubject(SplitViewContract.self), VerdictSubject(SplitViewContract.orientation),
            VerdictSubject(SplitViewContract.dividerThickness),
        ], needs: [VerdictSubject(ViewContract.layoutFrameChanged, on: RectangleContract.self)]) { s in
            let axis = State(wrappedValue: Orientation.horizontal)
            let gap = State(wrappedValue: 8.0)
            let frame = Received<[Double]>()
            s.start {
                VStack {
                    SplitView(axis.wrappedValue) {
                        Rectangle().splitLength(.fixed(50))
                        Rectangle().onEvent(ViewContract.layoutFrameChanged) { frame.values.append($0) }.id("last")
                    }
                    .dividerThickness(gap.projectedValue)
                    .width(200).height(160)
                }
            }
            let place = { frame.values.last.map(ViewFrameReport.place) }
            s.settle { place() == [58, 0, 142, 160] }
            s.expect(place(), [58, 0, 142, 160], "beside the first panel")
            let panel = try s.element("last")
            let native = panel.native
            axis.wrappedValue = .vertical
            gap.wrappedValue = 12
            s.settle { place() == [0, 62, 200, 98] }
            s.expect(place(), [0, 62, 200, 98], "below the first panel, after the thicker divider")
            s.expect(try s.element("last") === panel, true, "the same mounted panel")
            s.expect(try s.element("last").native === native, true, "the same native control")
        }
    }

    @MainActor
    private static var remembersTheDrag: ConformanceCase {
        ConformanceCase("anAdjustmentReturnsOnItsOwnAxis", proves: [
            VerdictSubject(SplitViewContract.resized), VerdictSubject(SplitViewContract.adjustments),
        ], needs: [
            VerdictSubject(SplitDividerContract.self), VerdictSubject(ViewContract.layoutFrameChanged, on: RectangleContract.self),
        ]) { s in
            let axis = State(wrappedValue: Orientation.horizontal)
            let first = Received<[Double]>()
            let middle = Received<[Double]>()
            let last = Received<[Double]>()
            s.start(clock: DriverClock()) {
                VStack {
                    SplitView(axis.wrappedValue) {
                        Rectangle().onEvent(ViewContract.layoutFrameChanged) { first.values.append($0) }
                        Rectangle().onEvent(ViewContract.layoutFrameChanged) { middle.values.append($0) }
                        Rectangle().onEvent(ViewContract.layoutFrameChanged) { last.values.append($0) }
                    }
                    .dividerThickness(8).width(316).height(316)
                }
            }
            let places = { [first, middle, last].map { $0.values.last.map(ViewFrameReport.place) ?? [] } }
            let original = [[0.0, 0, 100, 316], [108, 0, 100, 316], [216, 0, 100, 316]]
            s.settle { places() == original }
            s.expect(places(), original, "three equal panels")
            let divider = try s.element(ofType: .splitDivider)
            try s.perform(.pan(by: Point(x: 24, y: 0)), on: divider)
            let resized = [[0.0, 0, 124, 316], [132, 0, 76, 316], original[2]]
            s.settle { places() == resized }
            s.expect(places(), resized, "only the adjacent panels changed")
            axis.wrappedValue = .vertical
            let upright = [[0.0, 0, 316, 100], [0, 108, 316, 100], [0, 216, 316, 100]]
            s.settle { places() == upright }
            s.expect(places(), upright, "the vertical axis starts at its own lengths")
            axis.wrappedValue = .horizontal
            s.settle { places() == resized }
            s.expect(places(), resized, "the horizontal axis returns to its adjusted lengths")
        }
    }
}
