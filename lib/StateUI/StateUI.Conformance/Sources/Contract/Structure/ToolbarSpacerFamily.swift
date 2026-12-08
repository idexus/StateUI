// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `ToolbarSpacerContract` on a host: a `Spacer` on the bar at a page's foot stands as the bar's room between its
/// neighbors - flexible, or as wide as its `.width` says.
@_spi(Host) public enum ToolbarSpacerFamily: ConformanceFamily {
    public static let name = "ToolbarSpacer"

    public static var cases: [ConformanceCase] {
        [
            room("theBarsRoomStandsBetweenItsNeighbors", Spacer(), said: "|[a] ~ [b]|",
                 proves: VerdictSubject(ToolbarSpacerContract.self)),
            room("fixedRoomIsAsWideAsItSays", Spacer().width(12), said: "|[a] ~12 [b]|",
                 proves: VerdictSubject(ToolbarSpacerContract.width)),
            ConformanceCase("fixedRoomFollowsTheWidthItSays", proves: [VerdictSubject(ToolbarSpacerContract.width)]) { s in
                let width = State(wrappedValue: 12.0)
                s.start {
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        Text("Page").toolbar(.bottom) {
                            Button("A") {}.id("a")
                            Spacer().width(width.wrappedValue)
                            Button("B") {}.id("b")
                        }
                    } destination: { _ in Text("Pushed") }
                }
                let bar = { try s.bar(of: try shownPage(s), at: .bottom) }

                try s.settle { try bar() == "|[a] ~12 [b]|" }
                width.wrappedValue = 24
                try s.settle { try bar() == "|[a] ~24 [b]|" }
                s.expect(try bar(), "|[a] ~24 [b]|", "as wide as it says now")
            },
        ]
    }

    /// Two buttons on the bar at a page's foot, `spacer` between them: the bar says `said`.
    @MainActor
    private static func room(_ name: String, _ spacer: Spacer, said: String, proves: VerdictSubject) -> ConformanceCase {
        ConformanceCase(name, proves: [proves]) { s in
            s.start {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    Text("Page").toolbar(.bottom) {
                        Button("A") {}.id("a")
                        spacer
                        Button("B") {}.id("b")
                    }
                } destination: { _ in Text("Pushed") }
            }
            let bar = { try s.bar(of: try shownPage(s), at: .bottom) }

            try s.settle { try bar() == said }
            s.expect(try bar(), said)
        }
    }
}
