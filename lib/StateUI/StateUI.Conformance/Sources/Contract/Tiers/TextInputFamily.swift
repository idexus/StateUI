// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `TextInputContract` on a host: each keystroke's words land on the state and are heard once, typing stops at the
/// bound, and the program's words are shown and heard by nobody - each case made for every element wearing the tier.
@_spi(Host) public enum TextInputFamily: ConformanceFamily {
    public static let name = "TextInput"

    public static var cases: [ConformanceCase] { written.proving(TextInputContract.self) }

    /// Every case written for the contract: its own members, and a tier's its family takes up.
    @MainActor static var written: [ConformanceCase] {
        Specimens.wearing(TextInputContract.self).flatMap { element in
            [
                typed(element), bounded(element), writtenByTheProgram(element), readOnly(element), closed(element),
                filled(element), selected(element, bound: true), selected(element, bound: false),
                MemberCases.holds(TextInputContract.maximumLength, on: element, 10, then: 3),
                MemberCases.holds(PlaceholderElementContract.placeholder, on: element, "Name", then: "E-mail"),
                MemberCases.holds(
                    TextInputContract.placeholderColor, on: element, .red, then: .blue,
                    with: [Write(PlaceholderElementContract.placeholder, "Name")]),
                MemberCases.holds(TextInputContract.inputPurpose, on: element, .email, then: .url),
                MemberCases.holds(TextInputContract.isReadOnly, on: element, false, then: true),
                MemberCases.holds(TextInputContract.isSpellCheckEnabled, on: element, true, then: false),
                MemberCases.holds(TextInputContract.isTextPredictionEnabled, on: element, true, then: false),
                // Counted in characters, which a toolkit counts in UTF-16 units or Unicode scalars of its own.
                MemberCases.holds(
                    TextInputContract.selection, on: element, TextSelection(start: 2, count: 3),
                    then: TextSelection(start: 4, count: 1), with: [Write(TextElementContract.text, Self.words)]),
            ] + (element == "TextEditor" ? [] : [standsAsWideAsItsWords(element)])
                + (element == "SearchField" ? [] : [undone(element), undoReachesTheState(element)])
        }
    }

    /// Words whose characters are several UTF-16 units and scalars apiece: an emoji joined of four scalars, and a
    /// letter with its accent combined.
    static let words = "👩🏽‍💻ab👩🏽‍💻e\u{301}g"

    /// A field nothing sizes stands at least as wide as its placeholder, and with none as twenty digits - the words
    /// beside it in a `Text` the measure - whatever the platform's own field asks for.
    /// Design: docs/design/host/layout.md#a-fields-own-width
    @MainActor
    static func standsAsWideAsItsWords(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).standsAsWideAsItsWords", proves: [
            VerdictSubject(PlaceholderElementContract.placeholder, on: element),
        ], needs: [
            VerdictSubject(ViewContract.layoutFrameChanged, on: element), VerdictSubject(ViewContract.layoutFrameChanged, on: "Text"),
        ]) { s in
            for words in ["Search every note, folder and tag", nil] {
                let field = Received<[Double]>(), measure = Received<[Double]>()
                let said = words.map { [Write(PlaceholderElementContract.placeholder, $0)] as [any Worn] } ?? []
                s.start {
                    VStack {
                        HStack { ViewFamily.reporting(element, field, said) }
                        HStack { ViewFamily.reporting("Text", measure, [
                            Write(TextElementContract.text, words ?? String(repeating: "0", count: 20)),
                        ], id: "measure") }
                    }
                    .alignment(horizontal: .start)
                }

                s.settle { (field.values.last.map(ViewFrameReport.size)?.first ?? 0) > 0 && !measure.values.isEmpty }
                let width = field.values.last.map(ViewFrameReport.size)?.first ?? 0
                let least = measure.values.last.map(ViewFrameReport.size)?.first ?? .infinity
                s.expect(width >= least, true, "\(width) wide beside words \(least) wide - \(words ?? "twenty digits")")
            }
        }
    }

    /// What a field is for reaches what its platform fills it in from: a name it keeps, a new password, a code it
    /// received - each as the tree changes it.
    @MainActor
    static func filled(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).inputPurpose.reachesWhatThePlatformFillsIn", proves: [
            VerdictSubject(TextInputContract.inputPurpose, on: element),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let purpose = State(wrappedValue: InputPurpose.username)
            s.start {
                Specimens.page(element, [Write(TextInputContract.inputPurpose, purpose.wrappedValue)], beside: [
                    Button("Change") {
                        purpose.wrappedValue = purpose.wrappedValue == .username ? .newPassword : .oneTimeCode
                    }.id("change"),
                ])
            }
            let specimen = try s.specimen(element)
            s.expect(try s.filledIn(specimen), .username, "a name the platform keeps")

            for next in [InputPurpose.newPassword, .oneTimeCode] {
                try s.perform(.activate, on: s.element("change"))
                try s.settle { try s.filledIn(specimen) == next }
                s.expect(try s.filledIn(specimen), next, "what the tree changed it to")
            }
        }
    }

    /// A field the tree makes read only keeps the words it holds, whatever the user types.
    @MainActor
    static func readOnly(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).aReadOnlyFieldKeepsItsWords", proves: [
            VerdictSubject(TextInputContract.isReadOnly, on: element),
        ], needs: [VerdictSubject(TextElementContract.text, on: element)]) { s in
            let words = State(wrappedValue: "kept")
            s.start { VStack { field(element, words, [Write(TextInputContract.isReadOnly, true)]) } }
            let view = try s.element("field")

            try? s.perform(.type("changed"), on: view)
            s.turn()
            s.expect(words.wrappedValue, "kept", "the state keeps its words")
            s.expect(try s.held(TextElementContract.text, on: view), "kept", "and so does the field")
        }
    }

    /// A field the tree closes to input stays closed whatever else of its behavior the tree writes.
    @MainActor
    static func closed(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).aClosedFieldStaysClosedAsItsBehaviorChanges", proves: [
            VerdictSubject(TextInputContract.isReadOnly, on: element),
        ], needs: [VerdictSubject(EnabledElementContract.isEnabled, on: element), VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let words = State(wrappedValue: "kept")
            let readOnly = State(wrappedValue: true)
            s.start {
                VStack {
                    field(element, words, [
                        Write(EnabledElementContract.isEnabled, false),
                        Write(TextInputContract.isReadOnly, readOnly.wrappedValue),
                    ])
                    Button("Open") { readOnly.wrappedValue = false }.id("open")
                }
            }
            let view = try s.element("field")
            s.expect(try s.held(EnabledElementContract.isEnabled, on: view), false)

            try s.perform(.activate, on: s.element("open"))
            s.turn()
            s.expect(try s.held(EnabledElementContract.isEnabled, on: view), false, "no longer read only, still closed")
        }
    }

    /// A selection its user makes - by the keyboard, the pointer or a finger - reaches the state bound to it, in the
    /// characters a reader counts, and is heard once; one the program writes is heard by nobody.
    @MainActor
    static func selected(_ element: String, bound: Bool) -> ConformanceCase {
        let name = bound ? "aSelectionItsUserMakesIsTold" : "selectionIsReportedWithoutABinding"
        var subjects = [VerdictSubject(TextInputContract.selectionChanged, on: element)]
        if bound { subjects.append(VerdictSubject(TextInputContract.selection, on: element)) }
        return ConformanceCase("\(element).\(name)", proves: subjects, needs: [
            VerdictSubject(TextElementContract.text, on: element),
        ]) { s in
            let words = State(wrappedValue: Self.words)
            let selection = State(wrappedValue: TextSelection())
            let heard = Received<TextSelection>()
            @MainActor func observe<Input: TextInput>(_ input: Input) -> Input {
                let field = bound ? input.selection(selection.projectedValue) : input
                return field.onSelectionChanged { heard.values.append($0) }.id("field")
            }
            s.start {
                VStack {
                    if element == "SearchField" {
                        observe(SearchField(words.projectedValue))
                    } else if element == "TextEditor" {
                        observe(TextEditor(words.projectedValue))
                    } else {
                        observe(TextField(words.projectedValue))
                    }
                }
            }
            let view = try s.element("field")

            // Three characters from the third: the second woman, of seven UTF-16 units, among them.
            let made = TextSelection(start: 2, count: 3)
            try s.perform(.selectText(made), on: view)
            s.settle { heard.values.last == made }
            if bound { s.expect(selection.wrappedValue, made, "the selection on the state bound to it") }
            s.expect(heard.values.last, made, "heard as its user's")
            s.expect(heard.values.filter { $0 == made }.count, 1, "once")

            guard bound else { return }
            let told = heard.values.count
            selection.wrappedValue = TextSelection(start: 1)
            s.turn()
            s.expect(heard.values.count, told, "a selection the program writes is heard by nobody")
        }
    }

    /// Each keystroke's words reach the state, are heard once, and stay typed.
    @MainActor
    static func typed(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).eachKeystrokeIsHeardAndStaysTyped", proves: [
            VerdictSubject(TextInputContract.textChanged, on: element),
        ], needs: [VerdictSubject(TextElementContract.text, on: element)]) { s in
            let words = State(wrappedValue: "")
            let heard = Received<String>()
            s.start { VStack { field(element, words, [Hear(TextInputContract.textChanged) { heard.values.append($0) }]) } }
            let view = try s.element("field")

            for typed in ["A", "Ad", "Ada"] {
                try s.perform(.type(typed), on: view)
                s.settle { words.wrappedValue == typed }
            }

            s.expect(words.wrappedValue, "Ada")
            s.expect(heard.values, ["A", "Ad", "Ada"], "each keystroke heard once")
            s.expect(try s.held(TextElementContract.text, on: view), "Ada")
        }
    }

    /// Typing stops at the most characters the tree allows - characters, however many units each is to the platform.
    @MainActor
    static func bounded(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).typingStopsAtTheMaximumLength", proves: [
            VerdictSubject(TextInputContract.maximumLength, on: element),
        ], needs: [VerdictSubject(TextElementContract.text, on: element)]) { s in
            let words = State(wrappedValue: "")
            s.start { VStack { field(element, words, [Write(TextInputContract.maximumLength, 3)]) } }
            let view = try s.element("field")

            try s.perform(.type("Ada"), on: view)
            s.settle { words.wrappedValue == "Ada" }
            try s.perform(.type("Adam"), on: view)
            s.turn()

            s.expect(words.wrappedValue, "Ada")
            s.expect(try s.held(TextElementContract.text, on: view), "Ada")

            try s.perform(.type("😀😀😀😀"), on: view)
            s.settle { words.wrappedValue == "😀😀😀" }
            s.expect(words.wrappedValue, "😀😀😀", "three characters, two units each to some platforms")
            s.expect(try s.held(TextElementContract.text, on: view), "😀😀😀")
        }
    }

    /// An undo takes back the user's typing and never the program's words: typed and undone, the typing is taken
    /// back; typed, then written by the program and undone, the field holds the program's words, its state with them,
    /// and nothing is heard. The state after the first undo is `undoReachesTheState`'s.
    /// Design: docs/design/host/pages.md#undo-takes-back-typing
    @MainActor
    static func undone(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).anUndoTakesBackTypingNotTheProgramsWords", proves: [
            VerdictSubject(TextInputContract.textChanged, on: element),
        ], needs: [VerdictSubject(TextElementContract.text, on: element)]) { s in
            let words = State(wrappedValue: "Ada")
            let heard = Received<String>()
            s.start { VStack { field(element, words, [Hear(TextInputContract.textChanged) { heard.values.append($0) }]) } }
            let view = try s.element("field")

            try s.perform(.type("Grace"), on: view)
            s.settle { words.wrappedValue == "Grace" }
            // Taken back in one step or in several - a toolkit may keep typing over a selection as two.
            try s.perform(.edit(.undo), on: view)
            try s.settle { try s.held(TextElementContract.text, on: view) != "Grace" }
            s.expect(try s.held(TextElementContract.text, on: view) != "Grace", true, "the typing taken back")

            try s.perform(.type("Grace"), on: view)
            try s.settle { try s.held(TextElementContract.text, on: view) == "Grace" }
            words.wrappedValue = "Linus"
            try s.settle { try s.held(TextElementContract.text, on: view) == "Linus" }
            heard.values.removeAll()
            try s.perform(.edit(.undo), on: view)
            s.turn()
            s.expect(try s.held(TextElementContract.text, on: view), "Linus", "the program's words stand")
            s.expect(words.wrappedValue, "Linus")
            s.expect(heard.values, [], "nothing heard")
        }
    }

    /// An undo's change reaches the state as typing does: typed and undone, the state holds what the field holds,
    /// and the change is heard - in one step or in several, as the toolkit keeps typing over a selection.
    /// Design: docs/design/host/pages.md#undo-takes-back-typing
    @MainActor
    static func undoReachesTheState(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).anUndosChangeReachesTheState", proves: [
            VerdictSubject(TextInputContract.textChanged, on: element),
        ], needs: [VerdictSubject(TextElementContract.text, on: element)]) { s in
            let words = State(wrappedValue: "Ada")
            let heard = Received<String>()
            s.start { VStack { field(element, words, [Hear(TextInputContract.textChanged) { heard.values.append($0) }]) } }
            let view = try s.element("field")

            try s.perform(.type("Grace"), on: view)
            s.settle { words.wrappedValue == "Grace" }
            heard.values.removeAll()
            try s.undoHeard(on: view)
            try s.settle {
                let held = try s.held(TextElementContract.text, on: view)
                return held != "Grace" && words.wrappedValue == held
            }
            let held = try s.held(TextElementContract.text, on: view)
            s.expect(held != "Grace", true, "the typing taken back")
            s.expect(Optional(words.wrappedValue), held, "the state holds what the field holds")
            s.expect(heard.values.last, held, "the change heard")
        }
    }

    /// The program's words are shown, and not heard as typing.
    @MainActor
    static func writtenByTheProgram(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).theProgramsWordsAreShownAndNotHeardAsTyping", proves: [
            VerdictSubject(TextInputContract.textChanged, on: element),
        ], needs: [VerdictSubject(TextElementContract.text, on: element), VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let words = State(wrappedValue: "")
            let heard = Received<String>()
            s.start {
                VStack {
                    field(element, words, [Hear(TextInputContract.textChanged) { heard.values.append($0) }])
                    Button("Ada") { words.wrappedValue = "Ada" }.id("ada")
                }
            }
            let view = try s.element("field")

            try s.perform(.activate, on: s.element("ada"))
            try s.settle { try s.held(TextElementContract.text, on: view) == "Ada" }

            s.expect(try s.held(TextElementContract.text, on: view), "Ada")
            s.turn()
            s.expect(heard.values, [])
        }
    }

    /// A field of `element`'s kind over `words`, wearing `worn`, found by the id "field".
    @MainActor
    static func field(_ element: String, _ words: State<String>, _ worn: [any Worn] = []) -> AnyView {
        let dressing = Dressing(worn, id: "field")
        let field: any View = switch element {
        case "SearchField": dressing.dress(SearchField(words.projectedValue))
        case "TextEditor": dressing.dress(TextEditor(words.projectedValue))
        case "TextField": dressing.dress(TextField(words.projectedValue))
        default: Text("no field of \(element)")
        }
        return AnyView(field)
    }
}
