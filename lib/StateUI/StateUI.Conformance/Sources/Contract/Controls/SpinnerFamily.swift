// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `SpinnerContract` on a host: a spinner turns while its work runs, and stops when the tree says so - still, it
/// shows nothing in the room it keeps.
@_spi(Host) public enum SpinnerFamily: ConformanceFamily {
    public static let name = "Spinner"

    public static var cases: [ConformanceCase] {
        [
            MemberCases.standsAlone("Spinner"),
            ConformanceCase("aSpinnerTurnsWhileItsWorkRuns", proves: [
                VerdictSubject(SpinnerContract.isAnimating),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let running = State(wrappedValue: true)
                s.start {
                    VStack {
                        Spinner(running.wrappedValue).id("spinner")
                        Button("Stop") { running.wrappedValue = false }.id("stop")
                    }
                }
                let spinner = try s.element("spinner")
                s.expect(try s.held(SpinnerContract.isAnimating, on: spinner), true)

                try s.perform(.activate, on: s.element("stop"))
                try s.settle { try s.held(SpinnerContract.isAnimating, on: spinner) == false }

                s.expect(try s.held(SpinnerContract.isAnimating, on: spinner), false)
            },
            ConformanceCase("aStillSpinnerShowsNothingInItsRoom", proves: [
                VerdictSubject(SpinnerContract.isAnimating),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let running = State(wrappedValue: true)
                s.start {
                    VStack {
                        Spinner(running.wrappedValue).id("spinner")
                        Button("Stop") { running.wrappedValue = false }.id("stop")
                    }
                }
                // What a turning one shows is the platform's own: macOS draws it translucent, under what a read
                // counts as shown.
                let spinner = try s.element("spinner")
                s.expect(try s.held(SpinnerContract.isAnimating, on: spinner), true)
                let points = grid(in: try s.place(of: spinner))

                try s.perform(.activate, on: s.element("stop"))
                try s.settle { try s.colors(of: spinner, at: points).allSatisfy { $0 == nil } }
                s.expect(try s.colors(of: spinner, at: points).allSatisfy { $0 == nil }, true, "still, it shows nothing")
                let room = try s.place(of: spinner)
                s.expect(room.width > 0 && room.height > 0, true, "and keeps its room")
            },
            MemberCases.holds(SpinnerContract.isAnimating, on: "Spinner", false, then: true),
        ]
    }

    /// Every point of `room`, each in the middle of its own: a spinner's strokes are thin, and only their middles
    /// show opaque.
    private static func grid(in room: Rect) -> [Point] {
        let (columns, rows) = (Int(room.width), Int(room.height))
        return (0..<(columns * rows)).map { index in
            Point(x: Double(index % columns) + 0.5, y: Double(index / columns) + 0.5)
        }
    }
}
