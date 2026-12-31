// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A path fills its outline and follows a change of geometry.
@_spi(Host) public enum PathFamily: ConformanceFamily {
    public static let name = "Path"

    public static var cases: [ConformanceCase] {
        [
            MemberCases.standsAlone("Path"),
            ConformanceCase("aPathFollowsItsGeometry", proves: [
                VerdictSubject(PathContract.geometry),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let flipped = State(wrappedValue: false)
                s.start {
                    VStack {
                        let isFlipped = flipped.wrappedValue
                        let y = isFlipped ? 40.0 : 0.0
                        Path(PathGeometry(from: Point(x: 0, y: y)) { path in
                            path.line(to: Point(x: 40, y: y))
                            path.line(to: Point(x: isFlipped ? 40 : 0, y: 40 - y))
                            path.close()
                        })
                            .fill(.red).contentMode(.stretch).width(40).height(40).id("shape")
                        Button("Flip") { flipped.wrappedValue = true }.id("change")
                    }
                    .alignment(horizontal: .start)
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
