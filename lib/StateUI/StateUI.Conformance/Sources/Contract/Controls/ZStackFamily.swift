// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `ZStackContract` on a host: its children stand one over another, each filling the room where it names no area - or
/// no longer names one - the later over the earlier, and a press reaches the one in front.
@_spi(Host) public enum ZStackFamily: ConformanceFamily {
    public static let name = "ZStack"

    public static var cases: [ConformanceCase] {
        [
            MemberCases.standsAlone("ZStack"),
            receivesLocalValue,
            ConformanceCase("itsChildrenStandOneOverAnotherInItsRoom", proves: [VerdictSubject(ZStackContract.self)]) { s in
                let (back, front) = (Received<[Double]>(), Received<[Double]>())
                s.start {
                    VStack {
                        ZStack {
                            Rectangle()
                                .fill(.red)
                                .onEvent(ViewContract.layoutFrameChanged) { back.values.append($0) }.id("back")
                            Rectangle()
                                .fill(.blue)
                                .width(20)
                                .height(20)
                                .horizontalAlignment(.start)
                                .verticalAlignment(.start)
                                .onEvent(ViewContract.layoutFrameChanged) { front.values.append($0) }.id("front")
                        }
                        .width(60).height(40)
                    }
                    .horizontalAlignment(.start)
                    .verticalAlignment(.start)
                }

                s.settle { back.values.last.map(ViewFrameReport.place) == [0, 0, 60, 40] }
                s.expect(back.values.last.map(ViewFrameReport.place), [0, 0, 60, 40], "the whole room")
                s.expect(front.values.last.map(ViewFrameReport.place), [0, 0, 20, 20], "over it, where its alignment puts it")
            },
            ConformanceCase("aPressReachesTheChildInFront", proves: [VerdictSubject(ZStackContract.self)]) { s in
                s.start {
                    VStack {
                        ZStack {
                            Rectangle()
                                .fill(.red)
                                .id("back")
                            Rectangle()
                                .fill(.blue)
                                .width(20)
                                .height(20)
                                .horizontalAlignment(.start)
                                .verticalAlignment(.start)
                                .id("front")
                        }
                        .width(60).height(40)
                    }
                    .horizontalAlignment(.start)
                    .verticalAlignment(.start)
                }
                let (back, front) = (try s.element("back"), try s.element("front"))

                s.expect(try s.reaches(front, at: Point(x: 10, y: 10)), true, "the later child, where it stands")
                s.expect(try s.reaches(back, at: Point(x: 10, y: 10)), false, "not the one under it there")
                s.expect(try s.reaches(back, at: Point(x: 40, y: 30)), true, "the earlier one beside it")
            },
            ConformanceCase("aChildWhoseAreaGoesFillsTheRoom", proves: [VerdictSubject(ZStackContract.self)], needs: [
                VerdictSubject(ViewContract.area, on: "Rectangle"), VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
            ]) { s in
                let placed = State(wrappedValue: true)
                let frames = Received<[Double]>()
                s.start {
                    VStack {
                        ZStack {
                            let child = Rectangle().fill(.blue)
                            (placed.wrappedValue ? child.area(.absolute(Rect(x: 10, y: 20, width: 30, height: 15))) : child)
                                .onEvent(ViewContract.layoutFrameChanged) { frames.values.append($0) }.id("child")
                        }
                        .width(60).height(40)
                        .horizontalAlignment(.start)
                        Button("Free") { placed.wrappedValue = false }.id("free")
                    }
                    .horizontalAlignment(.start)
                    .verticalAlignment(.start)
                }

                s.settle { frames.values.last.map(ViewFrameReport.place) == [10, 20, 30, 15] }
                s.expect(frames.values.last.map(ViewFrameReport.place), [10, 20, 30, 15], "in its area")
                try s.perform(.activate, on: s.element("free"))
                s.settle { frames.values.last.map(ViewFrameReport.place) == [0, 0, 60, 40] }
                s.expect(frames.values.last.map(ViewFrameReport.place), [0, 0, 60, 40], "the whole room, its area gone")
            },
        ]
    }
}
