// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `MenuHeadingContract` on a host: a `Text` in a menu starts a section of its own - a line parting it from the
/// entries before, the entries after it still read and chosen - and a heading over nothing stands as nothing.
@_spi(Host) public enum MenuHeadingFamily: ConformanceFamily {
    public static let name = "MenuHeading"

    public static var cases: [ConformanceCase] { written.proving(MenuHeadingContract.self) }

    /// Every case written for a menu's heading: its own, and its words, which `TextElementFamily` takes up.
    @MainActor static var written: [ConformanceCase] {
        [
            ConformanceCase("aTextInAMenuHeadsTheSectionItStarts", proves: [
                VerdictSubject(MenuHeadingContract.self),
            ], needs: [
                VerdictSubject(ChoiceElementContract.selectedIndexChanged, on: MenuPickerContract.self),
            ]) { s in
                let size = State(wrappedValue: "M")
                s.start {
                    Text("Draft").contextMenu {
                        Button("Copy") {}
                        Text("Size")
                        Picker(["S", "M", "L"], selection: size.projectedValue).id("size")
                    }.id("draft")
                }
                s.expect(try s.menu(of: s.element("draft")), "Copy;-;S;M;L", "a line parting its section")

                try s.perform(.choose(2), on: s.element("size"))
                s.settle { size.wrappedValue == "L" }
                s.expect(size.wrappedValue, "L", "the rows under it chosen as any")
            },
            ConformanceCase("aHeadingOverNothingStandsAsNothing", proves: [
                VerdictSubject(MenuHeadingContract.self),
            ]) { s in
                s.start {
                    Text("Draft").contextMenu {
                        Button("Copy") {}
                        Text("Nothing")
                        Separator()
                        Button("Paste") {}
                        Text("Last")
                    }.id("draft")
                }
                s.expect(try s.menu(of: s.element("draft")), "Copy;-;Paste", "no line of its own, no words")
            },
            MemberCases.holds(TextElementContract.text, on: "MenuHeading", "Size", then: "Weight"),
        ]
    }
}
