// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `TextFieldContract` on a host: a field greets as it is typed into; it hides its words and still hears them as typed,
/// and keeps its words, its handle and the user's one edit and one submission as it hides and shows them.
@_spi(Host) public enum TextFieldFamily: ConformanceFamily {
    public static let name = "TextField"

    public static var cases: [ConformanceCase] {
        [
            MemberCases.standsAlone("TextField"),
            ConformanceCase("eachKeystrokeReachesTheStateAndTheGreeting", proves: [
                VerdictSubject(TextFieldContract.self),
            ], needs: [
                VerdictSubject(TextElementContract.text, on: TextFieldContract.self),
                VerdictSubject(TextElementContract.text, on: TextContract.self),
            ]) { s in
                let name = State(wrappedValue: "")
                s.start {
                    VStack {
                        Text(name.wrappedValue.isEmpty ? "Hello!" : "Hello, \(name.wrappedValue)!").id("greeting")
                        TextField(name.projectedValue).placeholder("Type your name").id("field")
                    }
                }
                let field = try s.element("field")

                for typed in ["A", "Ad", "Ada"] {
                    try s.perform(.type(typed), on: field)
                    s.settle { name.wrappedValue == typed }
                }

                s.expect(name.wrappedValue, "Ada")
                s.expect(try s.held(TextElementContract.text, on: field), "Ada")
                s.expect(try s.held(TextElementContract.text, on: s.element("greeting")), "Hello, Ada!")
            },
            ConformanceCase("aPasswordsWordsAreHeardAsTyped", proves: [
                VerdictSubject(TextFieldContract.isPassword, on: TextFieldContract.self),
            ], needs: [VerdictSubject(TextElementContract.text, on: TextFieldContract.self)]) { s in
                let secret = State(wrappedValue: "")
                s.start { VStack { TextField(secret.projectedValue).isPassword(true).id("field") } }
                let field = try s.element("field")
                s.expect(try s.held(TextFieldContract.isPassword, on: field), true)

                try s.perform(.type("hunter2"), on: field)
                s.settle { secret.wrappedValue == "hunter2" }
                s.expect(secret.wrappedValue, "hunter2", "a password's words reach the state as any field's")
            },
            hidingKeepsTheWordsAndTheHandle,
            MemberCases.holds(TextFieldContract.isPassword, on: TextFieldContract.nodeType.name, false, then: true),
        ]
    }

    /// A field whose words are hidden and shown again by a state keeps them, and the handle reaches the field
    /// standing after: the two switches and the program's words are heard by nobody, the user's one edit is heard
    /// once and one press of Return submits once - whatever control the host stands while the words are hidden.
    @MainActor
    static var hidingKeepsTheWordsAndTheHandle: ConformanceCase {
        let element = TextFieldContract.nodeType.name
        return ConformanceCase("hidingItsWordsKeepsThemAndItsHandle", proves: [
            VerdictSubject(TextFieldContract.isPassword, on: TextFieldContract.self),
        ], needs: [
            VerdictSubject(TextElementContract.text, on: element),
            VerdictSubject(TextInputContract.textChanged, on: element),
            VerdictSubject(SubmitElementContract.submitted, on: element),
            VerdictSubject(FocusElementContract.focus, on: element),
            VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
        ]) { s in
            let words = State(wrappedValue: "kot")
            let hidden = State(wrappedValue: false)
            let heard = Received<String>()
            let took = Received<Bool>()
            let handle = Control<TextField>()
            s.start {
                VStack {
                    TextField(words.projectedValue).isPassword(hidden.projectedValue)
                        .onTextChanged { heard.values.append($0) }
                        .onSubmitted { heard.values.append("submitted") }
                        .control(handle).id("field")
                    Button("Focus").onClicked(policy: .ignoreWhileRunning) { took.values.append(try await handle.focus()) }
                        .id("focus")
                }
            }
            try s.perform(.activate, on: s.element("focus"))
            s.settle { !took.values.isEmpty }
            s.expect(took.values, [true], "the field took the keyboard")

            hidden.wrappedValue = true
            try s.settle { try s.held(TextFieldContract.isPassword, on: s.element("field")) == true }
            s.expect(try s.held(TextElementContract.text, on: s.element("field")), "kot", "the words kept, hidden")
            hidden.wrappedValue = false
            try s.settle { try s.held(TextFieldContract.isPassword, on: s.element("field")) == false }
            s.expect(try s.held(TextElementContract.text, on: s.element("field")), "kot", "and shown again")

            // The handle reaches the field standing now, whichever control the host stood meanwhile.
            try s.perform(.activate, on: s.element("focus"))
            s.settle { took.values.count == 2 }
            s.expect(took.values, [true, true], "the same handle focuses the field standing now")
            s.expect(try s.focused(s.element("field")), true)

            words.wrappedValue = "dom"
            try s.settle { try s.held(TextElementContract.text, on: s.element("field")) == "dom" }
            s.turn()
            s.expect(heard.values, [], "the two switches and the program's words are heard by nobody")

            try s.perform(.type("domy"), on: s.element("field"))
            s.settle { words.wrappedValue == "domy" && heard.values.count == 1 }
            try s.perform(.submit, on: s.element("field"))
            s.settle { heard.values.count == 2 }
            s.turn()
            s.expect(heard.values, ["domy", "submitted"], "one edit heard once, one submission")
        }
    }
}
