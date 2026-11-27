// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `PathContract` on a host: a path is filled inside the figure its data draws, and drawn again when the tree changes
/// its data.
@_spi(Host) public enum PathFamily: ConformanceFamily {
    public static let name = "Path"

    public static var cases: [ConformanceCase] {
        [
            MemberCases.standsAlone("Path"),
            ConformanceCase("aPathIsFilledInsideTheFigureItsDataDraws", proves: [
                VerdictSubject(PathContract.data),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let flipped = State(wrappedValue: false)
                s.start {
                    VStack {
                        Path(flipped.wrappedValue ? "M 0 40 L 40 40 L 40 0 Z" : "M 0 0 L 40 0 L 0 40 Z")
                            .fill(.red).contentMode(.stretch).width(40).height(40).id("shape")
                        Button("Flip").onClicked { flipped.wrappedValue = true }.id("change")
                    }
                    .horizontalAlignment(.start)
                }
                let shape = try s.element("shape")
                try s.settle { try s.shows(.red, on: shape, at: Point(x: 5, y: 5)) }
                s.expect(try s.color(of: shape, at: Point(x: 35, y: 35)), nil, "outside the triangle")

                try s.perform(.activate, on: s.element("change"))
                try s.settle { try s.shows(.red, on: shape, at: Point(x: 35, y: 35)) }
                s.expect(try s.color(of: shape, at: Point(x: 5, y: 5)), nil, "the new figure's outside")
            },
        ]
    }
}
