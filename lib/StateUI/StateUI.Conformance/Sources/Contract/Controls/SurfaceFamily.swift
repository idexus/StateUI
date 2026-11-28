// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `SurfaceContract` on a host: a surface is made of its material, showing another as the tree writes it, takes the
/// room a ZStack offers it, and along a stack takes no room of its own - that case made for both stacks.
@_spi(Host) public enum SurfaceFamily: ConformanceFamily {
    public static let name = "Surface"

    public static var cases: [ConformanceCase] {
        [
            MemberCases.standsAlone("Surface"), madeOfItsMaterial, takesTheRoomOffered,
            takesNoRoomAlong("HStack"), takesNoRoomAlong("VStack"),
        ]
    }

    /// A surface is made of the color the tree gives it, corner to corner, and then of the one the tree writes.
    @MainActor
    static var madeOfItsMaterial: ConformanceCase {
        ConformanceCase("aSurfaceIsMadeOfItsMaterial", proves: [
            VerdictSubject(SurfaceContract.self),
        ], needs: [VerdictSubject(BackgroundElementContract.background, on: "Surface"), VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let warm = State(wrappedValue: true)
            s.start {
                VStack {
                    Surface(warm.wrappedValue ? Color.red : Color.blue)
                        .width(100)
                        .height(40)
                        .id("surface")
                    Button("Cool").onClicked { warm.wrappedValue = false }.id("change")
                }
                .horizontalAlignment(.start)
            }
            let surface = try s.element("surface")

            try s.settle { try s.shows(.red, on: surface, at: Point(x: 50, y: 20)) }
            s.expect(try s.color(of: surface, at: Point(x: 50, y: 20)), shows: .red, "its middle, its material")
            s.expect(
                try s.color(of: surface, at: Point(x: 2, y: 2)), shows: .red, "its corner: a surface given no shape is a rectangle")

            try s.perform(.activate, on: s.element("change"))
            try s.settle { try s.shows(.blue, on: surface, at: Point(x: 50, y: 20)) }
            s.expect(try s.color(of: surface, at: Point(x: 50, y: 20)), shows: .blue, "the material the tree wrote")
        }
    }

    /// In a ZStack 120 by 80 a surface stating no size stands in the whole room.
    @MainActor
    static var takesTheRoomOffered: ConformanceCase {
        ConformanceCase("aSurfaceTakesTheRoomAZStackOffers", proves: [
            VerdictSubject(SurfaceContract.self),
        ], needs: [VerdictSubject(ViewContract.layoutFrameChanged, on: "Surface")]) { s in
            let frames = Received<[Double]>()
            s.start {
                VStack {
                    ZStack {
                        Surface(.blue)
                            .onEvent(ViewContract.layoutFrameChanged) { frames.values.append($0) }
                    }
                    .width(120)
                    .height(80)
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }
            s.settle { frames.values.last.map(ViewFrameReport.place) == [0, 0, 120, 80] }
            s.expect(frames.values.last.map(ViewFrameReport.place), [0, 0, 120, 80], "the room its ZStack offers")
        }
    }

    /// In a stack 200 long, a surface stating no length and a box of 20, 8 apart: the surface takes no room along the
    /// stack, so the box stands at 8.
    @MainActor
    static func takesNoRoomAlong(_ stack: String) -> ConformanceCase {
        ConformanceCase("\(stack).aSurfaceTakesNoRoomAlongItsStack", proves: [
            VerdictSubject(SurfaceContract.self),
        ], needs: [VerdictSubject(ViewContract.layoutFrameChanged, on: "Rectangle")]) { s in
            let last = Received<[Double]>()
            s.start {
                VStack {
                    Stacked.stack(stack, spacing: 8) {
                        [
                            Surface(.blue),
                            Rectangle()
                                .fill(.red)
                                .width(20)
                                .height(20)
                                .onEvent(ViewContract.layoutFrameChanged) { last.values.append($0) },
                        ]
                    }
                    .width(stack == "HStack" ? 200 : 40)
                    .height(stack == "HStack" ? 40 : 200)
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }
            let along = stack == "HStack" ? 0 : 1
            s.settle { last.values.last.map(ViewFrameReport.place)?[along] == 8 }
            s.expect(last.values.last.map(ViewFrameReport.place)?[along], 8, "right after the surface and the spacing")
        }
    }
}
