// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `MenuSeparatorContract` on a host: a separator stands between the entries it parts, and goes where the tree takes
/// it away.
@_spi(Host) public enum MenuSeparatorFamily: ConformanceFamily {
    public static let name = "MenuSeparator"

    public static var cases: [ConformanceCase] {
        [
            ConformanceCase("aSeparatorPartsItsEntries", proves: [
                VerdictSubject(MenuSeparatorContract.self),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let parted = State(wrappedValue: true)
                s.start {
                    VStack {
                        Text("Row").contextMenu {
                            MenuItem("Cut")
                            if parted.wrappedValue { MenuSeparator() }
                            MenuItem("Delete")
                        }.id("row")
                        Button("Join").onClicked { parted.wrappedValue = false }.id("join")
                    }
                }
                let row = try s.element("row")
                s.expect(try s.menu(of: row), "Cut;-;Delete")

                try s.perform(.activate, on: s.element("join"))
                try s.settle { try s.menu(of: row) == "Cut;Delete" }
                s.expect(try s.menu(of: row), "Cut;Delete")
            },
        ]
    }
}
