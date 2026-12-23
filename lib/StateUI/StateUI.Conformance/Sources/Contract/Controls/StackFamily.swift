// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A stack places the same children along its declared axis.
@_spi(Host) public enum StackFamily: ConformanceFamily {
    public static let name = "Stack"

    public static var cases: [ConformanceCase] {
        [MemberCases.standsAlone("Stack"), changingOrientation, sizedByAHand, pushedByAHand] + horizontalCases + verticalCases
    }

    /// A child sized by a hand stands where its stack puts it in every frame, though what reads its size writes its words
    /// anew: no place glides after the finger.
    @MainActor
    private static var sizedByAHand: ConformanceCase {
        ConformanceCase("aChildSizedByAHandStaysWhereItsStackPutsIt", proves: [
            VerdictSubject(StackContract.self),
        ], needs: [VerdictSubject(RangeElementContract.value, on: SliderContract.self)]) { s in
            let clock = DriverClock()
            let width = State(wrappedValue: 120.0)
            s.start(clock: clock) {
                VStack {
                    VStack {
                        GeometryReader { geometry in Text("\(Int(geometry.size.width))") }
                            .width(width.projectedValue).height(40).alignment(horizontal: .center).id("panel")
                    }
                    .width(260).id("around")
                    Slider(width.projectedValue).minimum(100).maximum(240).width(240).id("slider")
                }
                .motionLaw(.eased(.milliseconds(500)), for: width.projectedValue)
            }
            let (panel, around) = (try s.element("panel"), try s.element("around"))
            s.settle { (try? s.place(of: panel).width).map { abs($0 - 120) < 1 } == true }
            for _ in 0..<4 {
                clock.now += 16
                s.frame()
            }
            var farthest = 0.0
            for step in 1...10 {
                let wanted = 120.0 + Double(step) * 8
                try s.perform(.slide(to: wanted), on: s.element("slider"))
                for _ in 0..<4 {
                    clock.now += 16
                    s.frame()
                    let (inner, outer) = (try s.place(of: panel), try s.place(of: around))
                    farthest = max(farthest, abs(inner.x + inner.width / 2 - outer.x - outer.width / 2))
                    if abs(inner.width - wanted) < 1 { break }
                }
                s.expect(try s.place(of: panel).width, wanted, within: 1, "as wide as the hand has it")
            }
            s.expect(farthest, 0, within: 1, "in the middle in every frame")
        }
    }

    /// What a size under a hand pushes goes with it in every frame, though the body writes the size's words anew beside each
    /// of its moves: the sized child in the middle of its stack, and what stands after a stack holding one.
    @MainActor
    private static var pushedByAHand: ConformanceCase {
        ConformanceCase("whatASizeUnderAHandPushesGoesWithIt", proves: [
            VerdictSubject(StackContract.self),
        ], needs: [VerdictSubject(RangeElementContract.value, on: SliderContract.self)]) { s in
            let clock = DriverClock()
            let width = State(wrappedValue: 120.0)
            s.start(clock: clock) {
                VStack {
                    VStack {
                        Text("\(Int(width.wrappedValue))")
                            .width(width.projectedValue).height(40).alignment(horizontal: .center).id("panel")
                    }
                    .width(260).id("around")
                    HStack {
                        VStack {
                            Text("\(Int(width.wrappedValue))").width(width.projectedValue).height(40).id("first")
                        }
                        Rectangle().width(20).height(20).id("after")
                    }
                    .width(400)
                    Slider(width.projectedValue).minimum(100).maximum(240).width(240).id("slider")
                }
                .motionLaw(.eased(.milliseconds(500)), for: width.projectedValue)
            }
            let (panel, around) = (try s.element("panel"), try s.element("around"))
            let (first, after) = (try s.element("first"), try s.element("after"))
            s.settle { (try? s.place(of: panel).width).map { abs($0 - 120) < 1 } == true }
            for _ in 0..<4 {
                clock.now += 16
                s.frame()
            }
            @MainActor func off() throws -> Double {
                let (inner, outer) = (try s.place(of: panel), try s.place(of: around))
                return abs(inner.x + inner.width / 2 - outer.x - outer.width / 2)
            }
            @MainActor func gap() throws -> Double {
                let (one, two) = (try s.place(of: first), try s.place(of: after))
                return two.x - one.x - one.width
            }
            let standing = try gap()
            var (farthest, late) = (0.0, 0.0)
            for step in 1...10 {
                let wanted = 120.0 + Double(step) * 8
                try s.perform(.slide(to: wanted), on: s.element("slider"))
                for _ in 0..<4 {
                    clock.now += 16
                    s.frame()
                    farthest = max(farthest, try off())
                    late = max(late, abs(try gap() - standing))
                    if abs(try s.place(of: panel).width - wanted) < 1 { break }
                }
                s.expect(try s.place(of: panel).width, wanted, within: 1, "as wide as the hand has it")
            }
            s.expect(farthest, 0, within: 1, "in the middle in every frame")
            s.expect(late, 0, within: 1, "right after it in every frame")
        }
    }

    @MainActor
    private static var changingOrientation: ConformanceCase {
        ConformanceCase("changingOrientationKeepsTheChildren", proves: [
            VerdictSubject(StackContract.self), VerdictSubject(StackContract.orientation),
        ], needs: [
            VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
            VerdictSubject(ViewContract.layoutFrame, on: RectangleContract.self),
        ]) { s in
            let vertical = State(wrappedValue: false)
            let frames = Received<[Double]>()
            s.start {
                VStack {
                    Stack(vertical.wrappedValue ? .vertical : .horizontal) {
                        Rectangle().width(20).height(20)
                        Rectangle().width(20).height(20)
                            .hearsLayoutFrame { frames.values.append($0) }
                            .id("cell")
                    }
                    .alignment(horizontal: .start, vertical: .top)
                    .id("stack")
                    Button("Rotate") { vertical.wrappedValue = true }.id("rotate")
                }
                .alignment(horizontal: .start, vertical: .top)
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
