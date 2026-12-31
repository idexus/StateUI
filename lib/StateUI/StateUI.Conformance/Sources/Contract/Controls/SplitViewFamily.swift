// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The same panels stand along either axis; each axis remembers the room a user gave its neighbors.
@_spi(Host) public enum SplitViewFamily: ConformanceFamily {
    public static let name = "SplitView"

    public static var cases: [ConformanceCase] {
        [MemberCases.standsAlone(name), changesAxis, remembersTheDrag, shutsWithoutTheKeyboard]
    }

    /// A panel shut to nothing shows nothing: the field in it that held the keyboard lets it go, so nothing is typed where
    /// nobody sees it, and takes it again once the panel is open.
    @MainActor
    private static var shutsWithoutTheKeyboard: ConformanceCase {
        ConformanceCase("aPanelShutToNothingLetsTheKeyboardGo", proves: [
            VerdictSubject(SplitViewContract.self),
        ], needs: [
            VerdictSubject(FocusElementContract.focus, on: "TextField"), VerdictSubject(ViewContract.layoutFrame, on: "Text"),
        ]) { s in
            let sizes = State(wrappedValue: SplitViewLayout())
            let shown = Received<[Double]>()
            s.start(reducesMotion: true) {
                VStack {
                    SplitView(.horizontal, layout: sizes.projectedValue) {
                        TextField(State(wrappedValue: "Draft").projectedValue).id("files")
                        Text("Preview").hearsLayoutFrame { shown.values.append($0) }.id("preview")
                    }
                    .dividerThickness(8).width(308).height(100)
                }
            }
            /// Where the second panel starts: past the first one's room and the divider.
            let start = { shown.values.last?[0] ?? -1 }
            let field = try s.element("files")
            s.settle { start() == 158 }
            s.expect(start(), 158, "two equal panels")
            try s.perform(.focus, on: field)
            try s.settle { try s.focused(field) }
            s.expect(try s.focused(field), true, "the field holds the keyboard")

            var shut = SplitViewLayout()
            shut[panel: .text("files"), along: .horizontal] = SplitPanelAdjustment(declared: .fill, value: .proportional(0))
            sizes.wrappedValue = shut
            s.settle { start() == 8 }
            s.expect(start(), 8, "the first panel shut to nothing")
            try s.settle { try !s.focused(field) }
            s.expect(try s.focused(field), false, "a field nobody sees keeps no keyboard")

            sizes.wrappedValue = SplitViewLayout()
            s.settle { start() == 158 }
            try s.perform(.focus, on: field)
            try s.settle { try s.focused(field) }
            s.expect(try s.focused(field), true, "open again, it takes it")
        }
    }

    @MainActor
    private static var changesAxis: ConformanceCase {
        ConformanceCase("theAxisPlacesTheSamePanels", proves: [
            VerdictSubject(SplitViewContract.self), VerdictSubject(SplitViewContract.orientation),
        ], needs: [VerdictSubject(ViewContract.layoutFrame, on: RectangleContract.self)]) { s in
            let axis = State(wrappedValue: Orientation.horizontal)
            let frame = Received<[Double]>()
            s.start {
                VStack {
                    SplitView(axis.wrappedValue) {
                        Rectangle().splitLength(.fixed(50))
                        Rectangle().hearsLayoutFrame { frame.values.append($0) }.id("last")
                    }
                    .dividerThickness(8)
                    .width(200).height(160)
                }
            }
            let place = { frame.values.last.map(ViewFrameReport.place) }
            s.settle { place() == [58, 0, 142, 160] }
            s.expect(place(), [58, 0, 142, 160], "beside the first panel")
            let panel = try s.element("last")
            let native = panel.native
            axis.wrappedValue = .vertical
            s.settle { place() == [0, 58, 200, 102] }
            s.expect(place(), [0, 58, 200, 102], "below the first panel, after its divider")
            s.expect(try s.element("last") === panel, true, "the same mounted panel")
            s.expect(try s.element("last").native === native, true, "the same native control")
        }
    }

    @MainActor
    private static var remembersTheDrag: ConformanceCase {
        ConformanceCase("anAdjustmentReturnsOnItsOwnAxis", proves: [
            VerdictSubject(SplitViewContract.resized), VerdictSubject(SplitViewContract.adjustments),
        ], needs: [
            VerdictSubject(SplitDividerContract.self), VerdictSubject(ViewContract.layoutFrame, on: RectangleContract.self),
        ]) { s in
            let axis = State(wrappedValue: Orientation.horizontal)
            let first = Received<[Double]>()
            let middle = Received<[Double]>()
            let last = Received<[Double]>()
            s.start(clock: DriverClock()) {
                VStack {
                    SplitView(axis.wrappedValue) {
                        Rectangle().hearsLayoutFrame { first.values.append($0) }
                        Rectangle().hearsLayoutFrame { middle.values.append($0) }
                        Rectangle().hearsLayoutFrame { last.values.append($0) }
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
