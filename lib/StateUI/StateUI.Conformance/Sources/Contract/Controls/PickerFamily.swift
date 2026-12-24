// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `PickerContract` on a host: it offers its choices, those the tree changes too, and shows the one the tree made; the
/// user's choice lands on the state once, the program's is shown and comes back from nobody; its list opened and
/// closed by the user is heard, opened by the program heard only as the user closes it. Values shown by labels show their
/// pictures in every form, words, picture or both as it says.
@_spi(Host) public enum PickerFamily: ConformanceFamily {
    public static let name = "Picker"

    public static var cases: [ConformanceCase] { written.proving(PickerContract.self) }

    /// Every case written for a picker: its own members, and its choice's, which `ChoiceElementFamily` takes up.
    @MainActor static var written: [ConformanceCase] {
        [
            MemberCases.standsAlone("Picker"),
            ConformanceCase("aPickerOffersItsChoicesAndShowsTheOneMade", proves: [
                VerdictSubject(ChoiceElementContract.options, on: PickerContract.self), VerdictSubject(ChoiceElementContract.selectedIndex, on: PickerContract.self),
            ]) { s in
                let size = State(wrappedValue: "M")
                s.start { VStack { Picker(["S", "M", "L"], selection: size.projectedValue).id("picker") } }
                let picker = try s.element("picker")

                s.expect(try s.held(ChoiceElementContract.options, on: picker), ["S", "M", "L"])
                s.expect(try s.held(ChoiceElementContract.selectedIndex, on: picker), 1)
            },
            ConformanceCase("aUsersChoiceLandsOnceAndTheProgramsComesBackFromNobody", proves: [
                VerdictSubject(ChoiceElementContract.selectedIndex, on: PickerContract.self),
                VerdictSubject(ChoiceElementContract.selectedIndexChanged, on: PickerContract.self),
            ], needs: [VerdictSubject(TextElementContract.text, on: TextContract.self), VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let size = State(wrappedValue: "M")
                let written = Received<String>()
                let sizes = ["S", "M", "L"]
                s.start {
                    VStack {
                        Text("size \(size.wrappedValue)").id("label")
                        Picker(sizes, selection: size.projectedValue)
                            .onSelectionChanged { written.values.append(size.wrappedValue) }
                            .id("picker")
                        Button("Small") { size.wrappedValue = "S" }.id("small")
                    }
                }
                let picker = try s.element("picker")
                let label = try s.element("label")

                try s.perform(.choose(2), on: picker)
                try s.settle { try written.values == ["L"] && s.held(TextElementContract.text, on: label) == "size L" }
                s.expect(written.values, ["L"])
                s.expect(try s.held(TextElementContract.text, on: label), "size L", "the state took the user's choice")

                try s.perform(.activate, on: s.element("small"))
                try s.settle { try s.held(ChoiceElementContract.selectedIndex, on: picker) == 0 }
                s.expect(try s.held(ChoiceElementContract.selectedIndex, on: picker), 0, "the program's selection shown")
                s.expect(written.values, ["L"], "and come back from nobody")
            },
            ConformanceCase("choicesTheTreeChangesAreOffered", proves: [
                VerdictSubject(ChoiceElementContract.options, on: PickerContract.self),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let more = State(wrappedValue: false)
                let size = State<String?>(wrappedValue: nil)
                s.start {
                    VStack {
                        Picker(more.wrappedValue ? ["S", "M", "L", "XL"] : ["S", "M"], selection: size.projectedValue)
                            .id("picker")
                        Button("More") { more.wrappedValue = true }.id("change")
                    }
                }
                let picker = try s.element("picker")

                try s.perform(.activate, on: s.element("change"))
                try s.settle { try s.held(ChoiceElementContract.options, on: picker) == ["S", "M", "L", "XL"] }
                s.expect(try s.held(ChoiceElementContract.options, on: picker), ["S", "M", "L", "XL"])
            },
            offersItsValues(as: .segmented),
            takesTheUsersChoice(as: .segmented),
            offersItsValues(as: .radio),
            takesTheUsersChoice(as: .radio),
            offersItsValues(as: .tabBar),
            takesTheUsersChoice(as: .tabBar),
        ] + PickerKind.allCases.map(showsItsPictures(as:)) + PickerKind.allCases.map(showsWhatItSays(as:))
            + PickerKind.allCases.map(keepsItsChoice(as:))
            + PickerKind.allCases.map(showsAValueThatComesWithItsOptions(as:))
            + PickerKind.allCases.map(showsItsWordsWhereNoPictureIsFound(as:))
            + PickerKind.allCases.flatMap { [standsItsPictures(.beside, as: $0), standsItsPictures(.overAndUnder, as: $0)] } + PickerKind.allCases.map(keepsItsValue(as:)) + PickerKind.allCases.map(saysNothingOfNothingNew(as:))
            + PickerKind.allCases.map(showsTheFinalSelection(as:))
            + PickerKind.allCases.map(tellsValuesOfOneNameApart(as:))
    }

    /// A picker of `kind` whose values show by labels shows each one's picture, and those the tree changes them to; its words
    /// stay its options, and the user's choice lands on the state.
    @MainActor static func showsItsPictures(as kind: PickerKind) -> ConformanceCase {
        let form = Specimens.name(PickerContract.kind, kind)
        return ConformanceCase("\(kind)ShowsThePicturesOfItsValues", proves: [
            VerdictSubject(ChoiceElementContract.icons, on: form),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let (turned, bare) = (State(wrappedValue: false), State(wrappedValue: ""))
            let place = State(wrappedValue: "Home")
            let files: [ImageSource] = ["test_dot.png", "test_wide.png"]
            s.start {
                VStack {
                    Picker(["Home", "Search", "Anywhere"], selection: place.projectedValue) { item in
                        let picture = files[(item == "Home") == turned.wrappedValue ? 1 : 0]
                        return Label(item, icon: item == "Anywhere" || item == bare.wrappedValue ? nil : picture)
                    }
                    .kind(kind)
                    // Every form draws a picture by itself; not every one beside its words.
                    .shows(.iconOnly)
                    .id("picker")
                    Button("Turn") { turned.wrappedValue = true }.id("turn")
                }
            }
            let picker = try s.element("picker")
            let held = { try s.held(ChoiceElementContract.icons, on: picker) }
            try s.settle { try held() == [files[0], files[1], nil] }
            s.expect(try held(), [files[0], files[1], nil], "each value's picture, and none for one that says none")
            s.expect(
                try s.held(ChoiceElementContract.options, on: picker), ["Home", "Search", "Anywhere"],
                "its words known all the same")

            try s.perform(.activate, on: s.element("turn"))
            try s.settle { try held() == [files[1], files[0], nil] }
            s.expect(try held(), [files[1], files[0], nil], "the pictures the tree changed them to")

            for (gone, shown) in [("Home", [nil, files[0], nil]), ("", [files[1], files[0], nil])] as [(String, [ImageSource?])] {
                bare.wrappedValue = gone
                try s.settle { try held() == shown }
                s.expect(try held(), shown, gone.isEmpty ? "its picture back" : "one value's picture gone")
                s.expect(try s.held(ChoiceElementContract.selectedIndex, on: picker), 0, "selected still")
            }

            try s.perform(.choose(1), on: picker)
            s.settle { place.wrappedValue == "Search" }
            s.expect(place.wrappedValue, "Search", "chosen by its picture")
        }
    }

    /// A picker of `kind` asked for its pictures alone shows its words where none is found: no choice stands blank.
    @MainActor static func showsItsWordsWhereNoPictureIsFound(as kind: PickerKind) -> ConformanceCase {
        let form = Specimens.name(PickerContract.kind, kind)
        return ConformanceCase("\(kind)ShowsItsWordsWhereNoPictureIsFound", proves: [
            VerdictSubject(TextAndIconElementContract.shows, on: form),
        ]) { s in
            s.start {
                VStack {
                    Picker(["Home", "Search"], selection: State(wrappedValue: "Home").projectedValue) {
                        Label($0, icon: "no_such_picture.png")
                    }
                    .kind(kind).shows(.iconOnly).id("picker")
                }
            }
            let held = { try s.held(TextAndIconElementContract.shows, on: s.element("picker")) }
            try s.settle { try held() == .textOnly }
            s.expect(try held(), .textOnly, "its words, no picture found to stand in their place")
        }
    }

    /// The sides of its words a value's picture is asked to stand on, in turn: a control one line tall holds two of them.
    enum PictureSides: String {
        case beside = "BesideTheirWords", overAndUnder = "OverTheirWordsAndUnder"

        var sides: [IconSide] { self == .beside ? [.end, .start] : [.top, .bottom] }
    }

    /// A picker of `kind` stands each value's picture on the side of its words its label says, and on another as it changes.
    @MainActor static func standsItsPictures(_ place: PictureSides, as kind: PickerKind) -> ConformanceCase {
        let form = Specimens.name(PickerContract.kind, kind)
        return ConformanceCase("\(kind)StandsItsPictures\(place.rawValue)", proves: [
            VerdictSubject(PickerContract.iconSides, on: form),
        ]) { s in
            let side = State(wrappedValue: place.sides[0])
            s.start {
                VStack {
                    Picker(["Home", "Search"], selection: State(wrappedValue: "Home").projectedValue) {
                        Label($0, icon: $0 == "Home" ? "test_dot.png" : "test_wide.png").iconSide(side.projectedValue)
                    }
                    .kind(kind).id("picker")
                }
            }
            let held = { try s.held(PickerContract.iconSides, on: s.element("picker")) }
            for next in place.sides + place.sides.prefix(1) {
                side.wrappedValue = next
                try s.settle { try held() == [next, next] }
                s.expect(try held(), [next, next], "\(next) of its words")
            }
        }
    }

    /// A picker of `kind` shows its values' words, their pictures, or both, as it says; one whose form draws only one of the two
    /// is asked for no more.
    @MainActor static func showsWhatItSays(as kind: PickerKind) -> ConformanceCase {
        let form = Specimens.name(PickerContract.kind, kind)
        return ConformanceCase("\(kind)ShowsWordsOrPicturesAsItSays", proves: [
            VerdictSubject(TextAndIconElementContract.shows, on: form),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let shown = State(wrappedValue: TextAndIconShown.iconOnly)
            s.start {
                VStack {
                    Picker(["Home", "Search"], selection: State(wrappedValue: "Home").projectedValue) {
                        Label($0, icon: $0 == "Home" ? "test_dot.png" : "test_wide.png")
                    }
                    .kind(kind).shows(shown.wrappedValue).id("picker")
                    Button("Words") { shown.wrappedValue = .textOnly }.id("words")
                    Button("Both") { shown.wrappedValue = .textAndIcon }.id("both")
                }
            }
            let held = { try s.held(TextAndIconElementContract.shows, on: s.element("picker")) }
            try s.settle { try held() == .iconOnly }
            s.expect(try held(), .iconOnly, "the pictures alone")

            try s.perform(.activate, on: s.element("words"))
            try s.settle { try held() == .textOnly }
            s.expect(try held(), .textOnly, "the words alone")

            guard kind != .segmented else { return }
            try s.perform(.activate, on: s.element("both"))
            try s.settle { try held() == .textAndIcon }
            s.expect(try held(), .textAndIcon, "the words beside the pictures")
        }
    }

    @MainActor static func showsTheFinalSelection(as kind: PickerKind) -> ConformanceCase {
        ConformanceCase("\(kind)ShowsTheSelectionTheProgramRestores", proves: [
            VerdictSubject(PickerContract.kind),
            VerdictSubject(ChoiceElementContract.selectedIndex, on: PickerContract.self),
            VerdictSubject(ChoiceElementContract.selectedIndexChanged, on: PickerContract.self),
        ]) { s in
            let size = State(wrappedValue: "M")
            let heard = Received<String>()
            s.start {
                VStack {
                    Picker(["S", "M", "L", "M"], selection: size.projectedValue)
                        .kind(kind)
                        .onSelectionChanged {
                            heard.values.append(size.wrappedValue)
                            if size.wrappedValue == "L" { size.wrappedValue = "M" }
                        }
                        .id("picker")
                }
            }
            let picker = try s.element("picker")
            for (choice, expected, reports) in [(2, 1, ["L"]), (3, 1, ["L"]), (0, 0, ["L", "S"])] {
                try s.perform(.choose(choice), on: picker)
                s.turn()
                try s.settle {
                    try s.held(ChoiceElementContract.selectedIndex, on: picker) == expected && heard.values == reports
                }
                s.expect(try s.held(ChoiceElementContract.selectedIndex, on: picker), expected, "after choosing \(choice)")
                s.expect(heard.values, reports, "no echo or duplicate selection after choosing \(choice)")
            }
            s.expect(size.wrappedValue, "S")
        }
    }

    /// A picker of `kind` whose user chooses the value it holds - at another place, an equal value - selects nothing
    /// new and nobody hears it; another value is heard once.
    @MainActor static func saysNothingOfNothingNew(as kind: PickerKind) -> ConformanceCase {
        ConformanceCase("\(kind)SaysNothingOfAChoiceThatSelectsNothingNew", proves: [
            VerdictSubject(PickerContract.kind),
            VerdictSubject(ChoiceElementContract.selectedIndexChanged, on: PickerContract.self),
        ]) { s in
            let letter = State(wrappedValue: "A")
            let heard = Received<String>()
            s.start {
                VStack {
                    Picker(["A", "B", "A"], selection: letter.projectedValue)
                        .onSelectionChanged { heard.values.append(letter.wrappedValue) }
                        .kind(kind)
                        .id("picker")
                }
            }
            let picker = try s.element("picker")

            try s.perform(.choose(2), on: picker)
            s.turn()
            s.expect(heard.values, [], "the value it holds, chosen at another place, says nothing")

            try s.perform(.choose(1), on: picker)
            s.settle { heard.values == ["B"] }
            s.expect(heard.values, ["B"], "another value heard once")
        }
    }

    /// A picker of `kind` whose values change their order keeps the value it holds, at its new
    /// place, and tells nobody.
    @MainActor static func keepsItsValue(as kind: PickerKind) -> ConformanceCase {
        ConformanceCase("\(kind)KeepsItsValueAsItsValuesChangeTheirOrder", proves: [
            VerdictSubject(PickerContract.kind), VerdictSubject(ChoiceElementContract.options, on: PickerContract.self),
            VerdictSubject(ChoiceElementContract.selectedIndex, on: PickerContract.self),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let reversed = State(wrappedValue: false)
            let size = State(wrappedValue: "S")
            let heard = Received<String>()
            s.start {
                VStack {
                    Picker(reversed.wrappedValue ? ["L", "M", "S"] : ["S", "M", "L"], selection: size.projectedValue)
                        .onSelectionChanged { heard.values.append(size.wrappedValue) }
                        .kind(kind)
                        .id("picker")
                    Button("Reverse") { reversed.wrappedValue = true }.id("reverse")
                }
            }
            let picker = try s.element("picker")
            s.expect(try s.held(ChoiceElementContract.selectedIndex, on: picker), 0)

            try s.perform(.activate, on: s.element("reverse"))
            try s.settle {
                try s.held(ChoiceElementContract.options, on: picker) == ["L", "M", "S"]
                    && s.held(ChoiceElementContract.selectedIndex, on: picker) == 2
            }
            s.expect(try s.held(ChoiceElementContract.options, on: picker), ["L", "M", "S"])
            s.expect(try s.held(ChoiceElementContract.selectedIndex, on: picker), 2, "the same value at its new place")
            s.expect(size.wrappedValue, "S", "the state holds it still")
            s.turn()
            s.expect(heard.values, [], "and nobody heard a choice")
        }
    }

    /// A picker of `kind` whose two values of one name change places tells them apart: the one selected stands where it went,
    /// and a choice is the value standing there now.
    @MainActor static func tellsValuesOfOneNameApart(as kind: PickerKind) -> ConformanceCase {
        ConformanceCase("\(kind)TellsTwoValuesOfOneNameApart", proves: [
            VerdictSubject(PickerContract.kind), VerdictSubject(ChoiceElementContract.optionsVersion, on: PickerContract.self),
        ]) { s in
            let documents = State(wrappedValue: ["Document#1", "Document#2"])
            let picked = State<String?>(wrappedValue: nil)
            let heard = Received<String?>()
            s.start {
                VStack {
                    Picker(documents.wrappedValue, selection: picked.projectedValue) { _ in "Document" }
                        .onSelectionChanged { heard.values.append(picked.wrappedValue) }
                        .kind(kind)
                        .id("picker")
                }
            }
            let picker = try s.element("picker")
            try s.perform(.choose(1), on: picker)
            s.settle { heard.values.count == 1 }
            s.expect(picked.wrappedValue, "Document#2")

            documents.wrappedValue.reverse()
            try s.settle { try s.held(ChoiceElementContract.selectedIndex, on: picker) == 0 }
            s.expect(try s.held(ChoiceElementContract.selectedIndex, on: picker), 0, "the document chosen, where it stands now")

            try s.perform(.choose(1), on: picker)
            s.settle { heard.values.count == 2 }
            s.expect(picked.wrappedValue, "Document#1", "the document standing there now")
            s.expect(heard.values, ["Document#2", "Document#1"])
        }
    }

    /// A picker of `kind` whose options say other words, each value at its place, shows the value it holds selected still,
    /// and tells nobody.
    @MainActor static func keepsItsChoice(as kind: PickerKind) -> ConformanceCase {
        ConformanceCase("\(kind)KeepsItsChoiceAsItsOptionsSayOtherWords", proves: [
            VerdictSubject(PickerContract.kind), VerdictSubject(ChoiceElementContract.options, on: PickerContract.self),
            VerdictSubject(ChoiceElementContract.selectedIndex, on: PickerContract.self),
        ]) { s in
            let (size, times) = (State(wrappedValue: "M"), State(wrappedValue: 1))
            let heard = Received<String>()
            s.start {
                VStack {
                    Picker(["S", "M", "L"], selection: size.projectedValue) {
                        Label("\($0) \(times.wrappedValue)", icon: "test_dot.png")
                    }
                        .onSelectionChanged { heard.values.append(size.wrappedValue) }
                        .kind(kind).id("picker")
                }
            }
            let picker = try s.element("picker")
            try s.settle { try s.held(ChoiceElementContract.selectedIndex, on: picker) == 1 }
            for time in 2...3 {
                times.wrappedValue = time
                try s.settle {
                    try s.held(ChoiceElementContract.options, on: picker) == ["S \(time)", "M \(time)", "L \(time)"]
                        && s.held(ChoiceElementContract.selectedIndex, on: picker) == 1
                }
                s.turn()
                s.expect(try s.held(ChoiceElementContract.selectedIndex, on: picker), 1, "selected still, time \(time)")
            }
            s.expect(size.wrappedValue, "M")
            s.expect(heard.values, [], "nobody chose")
        }
    }

    /// A picker of `kind` whose options come after it stands shows the value it holds among them, one that comes and is
    /// selected in one step, and another as its options shrink past the one selected.
    @MainActor static func showsAValueThatComesWithItsOptions(as kind: PickerKind) -> ConformanceCase {
        ConformanceCase("\(kind)ShowsAValueThatComesWithItsOptions", proves: [
            VerdictSubject(PickerContract.kind), VerdictSubject(ChoiceElementContract.options, on: PickerContract.self),
            VerdictSubject(ChoiceElementContract.selectedIndex, on: PickerContract.self),
        ]) { s in
            let (size, sizes) = (State(wrappedValue: "M"), State(wrappedValue: ["S"]))
            let heard = Received<String>()
            s.start {
                VStack {
                    Picker(sizes.wrappedValue, selection: size.projectedValue)
                        .onSelectionChanged { heard.values.append(size.wrappedValue) }
                        .kind(kind).id("picker")
                }
            }
            let picker = try s.element("picker")
            for (options, value, place) in [
                (["S", "M", "L"], "M", 1), (["S", "M", "L", "XL"], "XL", 3), (["S", "M"], "S", 0),
            ] {
                (sizes.wrappedValue, size.wrappedValue) = (options, value)
                try s.settle {
                    try s.held(ChoiceElementContract.options, on: picker) == options
                        && s.held(ChoiceElementContract.selectedIndex, on: picker) == place
                }
                s.turn()
                s.expect(try s.held(ChoiceElementContract.selectedIndex, on: picker), place, "\(value) among \(options)")
            }
            s.expect(heard.values, [], "nobody chose")
        }
    }

    /// A picker of `kind` offers its values and shows the one selected, and the one the program selects.
    @MainActor static func offersItsValues(as kind: PickerKind) -> ConformanceCase {
        ConformanceCase("\(kind)OffersItsValuesAndShowsTheOneSelected", proves: [
            VerdictSubject(PickerContract.kind), VerdictSubject(ChoiceElementContract.options, on: PickerContract.self),
            VerdictSubject(ChoiceElementContract.selectedIndex, on: PickerContract.self),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let size = State(wrappedValue: "M")
            s.start {
                VStack {
                    Picker(["S", "M", "L"], selection: size.projectedValue).kind(kind).id("picker")
                    Button("Small") { size.wrappedValue = "S" }.id("small")
                }
            }
            let picker = try s.element("picker")
            s.expect(try s.held(ChoiceElementContract.options, on: picker), ["S", "M", "L"])
            s.expect(try s.held(ChoiceElementContract.selectedIndex, on: picker), 1, "the value the state holds")

            try s.perform(.activate, on: s.element("small"))
            try s.settle { try s.held(ChoiceElementContract.selectedIndex, on: picker) == 0 }
            s.expect(try s.held(ChoiceElementContract.selectedIndex, on: picker), 0, "the program's selection shown")
        }
    }

    /// A picker of `kind` takes the user's choice, which lands on the state as its value once.
    @MainActor static func takesTheUsersChoice(as kind: PickerKind) -> ConformanceCase {
        ConformanceCase("\(kind)TakesTheUsersChoice", proves: [
            VerdictSubject(PickerContract.kind), VerdictSubject(ChoiceElementContract.selectedIndexChanged, on: PickerContract.self),
        ], needs: [VerdictSubject(TextElementContract.text, on: TextContract.self)]) { s in
            let size = State(wrappedValue: "M")
            let written = Received<String>()
            let sizes = ["S", "M", "L"]
            s.start {
                VStack {
                    Text("size \(size.wrappedValue)").id("label")
                    Picker(sizes, selection: size.projectedValue)
                        .onSelectionChanged { written.values.append(size.wrappedValue) }
                        .kind(kind)
                        .id("picker")
                }
            }
            try s.perform(.choose(2), on: s.element("picker"))
            try s.settle { try s.held(TextElementContract.text, on: s.element("label")) == "size L" }
            s.expect(try s.held(TextElementContract.text, on: s.element("label")), "size L")
            s.expect(written.values, ["L"], "the user's choice landed once")
        }
    }
}
