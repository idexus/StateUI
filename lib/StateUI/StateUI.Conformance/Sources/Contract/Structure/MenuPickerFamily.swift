// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `MenuPickerContract` on a host: a picker in a menu stands there as its options, the selected one checked; a row
/// chosen selects its value once, wherever that stands among the options now, and nothing once it is gone.
@_spi(Host) public enum MenuPickerFamily: ConformanceFamily {
    public static let name = "MenuPicker"

    public static var cases: [ConformanceCase] { written.proving(MenuPickerContract.self) }

    /// Every case written for a picker in a menu: its own members, and those of its choice and of its being
    /// enabled, which `ChoiceElementFamily` and `EnabledElementFamily` take up.
    @MainActor static var written: [ConformanceCase] {
        [
            ConformanceCase("aPickerStandsInItsMenuAsItsOptionsTheSelectedOneChecked", proves: [
                VerdictSubject(MenuPickerContract.self),
                VerdictSubject(ChoiceElementContract.options, on: MenuPickerContract.self),
                VerdictSubject(ChoiceElementContract.selectedIndex, on: MenuPickerContract.self),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let size = State(wrappedValue: "M")
                s.start {
                    VStack {
                        Text("Draft").contextMenu { Picker(["S", "M", "L"], selection: size.projectedValue).id("size") }
                            .id("draft")
                        Button("Small") { size.wrappedValue = "S" }.id("small")
                    }
                }
                let picker = try s.element("size")

                s.expect(try s.menu(of: s.element("draft")), "S;M;L", "its options, rows of the menu")
                s.expect(try s.held(ChoiceElementContract.options, on: picker), ["S", "M", "L"])
                s.expect(try s.held(ChoiceElementContract.selectedIndex, on: picker), 1, "the state's value checked")

                try s.perform(.activate, on: s.element("small"))
                try s.settle { try s.held(ChoiceElementContract.selectedIndex, on: picker) == 0 }
                s.expect(try s.held(ChoiceElementContract.selectedIndex, on: picker), 0, "the program's selection checked")
            },
            ConformanceCase("aPickersRowsShowTheirPictures", proves: [
                VerdictSubject(ChoiceElementContract.icons, on: MenuPickerContract.self),
            ]) { s in
                let pictures = State<[String: ImageSource]>(wrappedValue: ["Home": "test_dot.png", "Search": "test_wide.png"])
                let place = State(wrappedValue: "Home")
                s.start {
                    VStack {
                        Text("Draft").contextMenu {
                            Picker(["Home", "Search"], selection: place.projectedValue) {
                                Label($0, icon: pictures.wrappedValue[$0])
                            }
                            .id("place")
                        }
                        .id("draft")
                    }
                }
                let picker = try s.element("place")
                s.expect(try s.held(ChoiceElementContract.icons, on: picker), ["test_dot.png", "test_wide.png"], "each with its picture")

                // One row's picture goes, then every row's, and one comes back: the words, the names of the rows, stay.
                let turns: [(said: String, pictures: [String: ImageSource], shown: [ImageSource?])] = [
                    ("one gone", ["Search": "test_wide.png"], [nil, "test_wide.png"]), ("all gone", [:], [nil, nil]),
                    ("one back", ["Home": "test_dot.png"], ["test_dot.png", nil]),
                ]
                for turn in turns {
                    pictures.wrappedValue = turn.pictures
                    let shown = { () throws -> [ImageSource?] in
                        let held = try s.held(ChoiceElementContract.icons, on: picker) ?? []
                        return held.isEmpty ? [nil, nil] : held
                    }
                    try s.settle { try shown() == turn.shown }
                    s.expect(try shown(), turn.shown, "\(turn.said): the pictures of the rows")
                    s.expect(try s.menu(of: s.element("draft")), "Home;Search", "\(turn.said): the rows' words")
                    s.expect(try s.held(ChoiceElementContract.selectedIndex, on: picker), 0, "\(turn.said): the row checked")
                }
            },
            ConformanceCase("aPickerSelectingNoneChecksNoRow", proves: [
                VerdictSubject(ChoiceElementContract.selectedIndex, on: MenuPickerContract.self),
            ]) { s in
                let size = State<String?>(wrappedValue: nil)
                s.start {
                    Text("Draft").contextMenu { Picker(["S", "M"], selection: size.projectedValue).id("size") }.id("draft")
                }

                s.expect(try s.held(ChoiceElementContract.selectedIndex, on: s.element("size")), -1)
            },
            ConformanceCase("optionsTheTreeChangesStandInTheMenu", proves: [
                VerdictSubject(ChoiceElementContract.options, on: MenuPickerContract.self),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let more = State(wrappedValue: false)
                let size = State<String?>(wrappedValue: nil)
                s.start {
                    VStack {
                        Text("Draft").contextMenu {
                            Picker(more.wrappedValue ? ["S", "M", "L"] : ["S", "M"], selection: size.projectedValue)
                                .id("size")
                        }.id("draft")
                        Button("More") { more.wrappedValue = true }.id("more")
                    }
                }
                let picker = try s.element("size")

                try s.perform(.activate, on: s.element("more"))
                try s.settle { try s.held(ChoiceElementContract.options, on: picker) == ["S", "M", "L"] }
                s.expect(try s.held(ChoiceElementContract.options, on: picker), ["S", "M", "L"])
                s.expect(try s.menu(of: s.element("draft")), "S;M;L")
            },
            ConformanceCase("theCheckedValueStaysCheckedAsItsOptionsChangeTheirOrder", proves: [
                VerdictSubject(ChoiceElementContract.options, on: MenuPickerContract.self),
                VerdictSubject(ChoiceElementContract.selectedIndex, on: MenuPickerContract.self),
            ]) { s in
                let sizes = State(wrappedValue: ["S", "M", "L"])
                let size = State(wrappedValue: "S")
                let heard = Received<String>()
                s.start {
                    Text("Draft").contextMenu {
                        Picker(sizes.wrappedValue, selection: size.projectedValue)
                            .onSelectionChanged { heard.values.append(size.wrappedValue) }
                            .id("size")
                    }.id("draft")
                }
                let picker = try s.element("size")
                s.expect(try s.held(ChoiceElementContract.selectedIndex, on: picker), 0)

                sizes.wrappedValue.reverse()
                try s.settle { try s.held(ChoiceElementContract.options, on: picker) == ["L", "M", "S"] }
                s.expect(try s.held(ChoiceElementContract.selectedIndex, on: picker), 2, "the same value checked at its new place")
                s.expect(size.wrappedValue, "S", "the state holds it still")
                s.turn()
                s.expect(heard.values, [], "and nobody heard a choice")
            },
            ConformanceCase("pickersInMenusKeepTheirOwnMarks", proves: [
                VerdictSubject(ChoiceElementContract.selectedIndex, on: MenuPickerContract.self),
            ]) { s in
                let size = State(wrappedValue: "M")
                let shade = State(wrappedValue: "Light")
                let letter = State(wrappedValue: "B")
                s.start {
                    VStack {
                        Text("Draft").contextMenu {
                            Picker(["S", "M", "L"], selection: size.projectedValue).id("size")
                            Separator()
                            Picker(["Light", "Dark"], selection: shade.projectedValue).id("shade")
                        }.id("draft")
                        Text("Note").contextMenu {
                            Picker(["A", "B"], selection: letter.projectedValue).id("letter")
                        }.id("note")
                    }
                }
                let marks = {
                    try ["size", "shade", "letter"].map { try s.held(ChoiceElementContract.selectedIndex, on: s.element($0)) }
                }
                s.expect(try marks(), [1, 0, 1], "each picker's own value checked")

                try s.perform(.choose(2), on: s.element("size"))
                try s.settle { try marks() == [2, 0, 1] }
                s.expect(try marks(), [2, 0, 1], "a choice in one moves its own mark alone")

                try s.perform(.choose(0), on: s.element("letter"))
                try s.settle { try marks() == [2, 0, 0] }
                s.expect(try marks(), [2, 0, 0], "and one in another menu moves that one's alone")
            },
            ConformanceCase("aRowOfAnEqualValueSaysNothing", proves: [
                VerdictSubject(ChoiceElementContract.selectedIndexChanged, on: MenuPickerContract.self),
            ]) { s in
                let letter = State(wrappedValue: "A")
                let heard = Received<String>()
                s.start {
                    Text("Draft").contextMenu {
                        Picker(["A", "B", "A"], selection: letter.projectedValue)
                            .onSelectionChanged { heard.values.append(letter.wrappedValue) }
                            .id("letters")
                    }.id("draft")
                }
                let picker = try s.element("letters")

                try s.perform(.choose(2), on: picker)
                s.turn()
                s.expect(heard.values, [], "the value it holds, at another row, says nothing")

                try s.perform(.choose(1), on: picker)
                s.settle { heard.values == ["B"] }
                s.expect(heard.values, ["B"], "another value heard once")
            },
            ConformanceCase("aRowChosenSelectsItsOptionOnce", proves: [
                VerdictSubject(ChoiceElementContract.selectedIndex, on: MenuPickerContract.self),
                VerdictSubject(ChoiceElementContract.selectedIndexChanged, on: MenuPickerContract.self),
            ]) { s in
                let size = State(wrappedValue: "M")
                let heard = Received<String>()
                s.start {
                    Text("Draft").contextMenu {
                        Picker(["S", "M", "L"], selection: size.projectedValue)
                            .onSelectionChanged { heard.values.append(size.wrappedValue) }
                            .id("size")
                    }.id("draft")
                }
                let picker = try s.element("size")

                try s.perform(.choose(2), on: picker)
                s.settle { heard.values == ["L"] }
                s.expect(heard.values, ["L"], "heard once, the state already where the user left it")
                s.expect(size.wrappedValue, "L")
                try s.settle { try s.held(ChoiceElementContract.selectedIndex, on: picker) == 2 }
                s.expect(try s.held(ChoiceElementContract.selectedIndex, on: picker), 2, "the row chosen checked")

                try s.perform(.choose(2), on: picker)
                s.turn()
                s.expect(heard.values, ["L"], "the checked row chosen again says nothing")
            },
            ConformanceCase("aChoiceTheProgramTakesBackLeavesTheMarkWhereTheTreeSays", proves: [
                VerdictSubject(ChoiceElementContract.selectedIndex, on: MenuPickerContract.self),
            ], needs: [VerdictSubject(ChoiceElementContract.selectedIndexChanged, on: MenuPickerContract.self)]) { s in
                let size = State(wrappedValue: "M")
                s.start {
                    Text("Draft").contextMenu {
                        Picker(["S", "M", "L"], selection: size.projectedValue)
                            .onSelectionChanged { size.wrappedValue = "M" }
                            .id("size")
                    }.id("draft")
                }
                let picker = try s.element("size")

                try s.perform(.choose(2), on: picker)
                s.turn()
                s.expect(size.wrappedValue, "M", "the program took the choice back")
                s.expect(try s.held(ChoiceElementContract.selectedIndex, on: picker), 1, "the row the tree says checked")
            },
            ConformanceCase("aRowChoosesTheValueItWasShownFor", proves: [
                VerdictSubject(ChoiceElementContract.optionNumbers, on: MenuPickerContract.self),
            ], needs: [VerdictSubject(ChoiceElementContract.selectedIndexChanged, on: MenuPickerContract.self)]) { s in
                // Two documents of one caption: their swap leaves every word of the menu as it was.
                let documents = State(wrappedValue: ["Document#1", "Document#2"])
                let picked = State<String?>(wrappedValue: nil)
                let heard = Received<String?>()
                s.start {
                    Text("Draft").contextMenu {
                        Picker(documents.wrappedValue, selection: picked.projectedValue) { _ in "Document" }
                            .onSelectionChanged { heard.values.append(picked.wrappedValue) }
                            .id("documents")
                    }.id("draft")
                }
                let picker = try s.element("documents")
                let stale = try s.heldRow(1, of: picker)

                // The program swaps them under the open menu, nothing pressed: a press could take the menu down.
                documents.wrappedValue.reverse()
                s.turn()
                try s.choose(stale)
                s.turn()
                s.expect(picked.wrappedValue, "Document#2", "the document the row was shown for, not the one at its place now")
                s.expect(heard.values, ["Document#2"])
                try s.settle { try s.held(ChoiceElementContract.selectedIndex, on: picker) == 0 }
                s.expect(try s.held(ChoiceElementContract.selectedIndex, on: picker), 0, "checked where it stands now")

                let other = try s.heldRow(1, of: picker)
                documents.wrappedValue = ["Document#2", "Document#3"]
                s.turn()
                try s.choose(other)
                s.turn()
                s.expect(picked.wrappedValue, "Document#2", "a row whose document is gone chooses nothing")
                s.expect(heard.values, ["Document#2"], "and nobody hears it")
            },
            ConformanceCase("aDisabledPickersRowsCannotBeChosen", proves: [
                VerdictSubject(EnabledElementContract.isEnabled, on: MenuPickerContract.self),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let enabled = State(wrappedValue: true)
                let size = State(wrappedValue: "M")
                s.start {
                    VStack {
                        Text("Draft").contextMenu {
                            Picker(["S", "M"], selection: size.projectedValue).isEnabled(enabled.wrappedValue).id("size")
                        }.id("draft")
                        Button("Lock") { enabled.wrappedValue = false }.id("lock")
                    }
                }
                let picker = try s.element("size")
                s.expect(try s.held(EnabledElementContract.isEnabled, on: picker), true)

                try s.perform(.activate, on: s.element("lock"))
                try s.settle { try s.held(EnabledElementContract.isEnabled, on: picker) == false }
                s.expect(try s.held(EnabledElementContract.isEnabled, on: picker), false, "its rows cannot be chosen")
                s.expect(try s.menu(of: s.element("draft")), "!S;!M")
            },
        ]
    }
}
