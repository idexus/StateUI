// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `TextFieldContract` on a host: a field greets as it is typed into, a password's words are heard as typed, Enter
/// submits it once, and a return saying Next hands the keyboard on.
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
                VerdictSubject(TextFieldContract.isPassword),
            ], needs: [VerdictSubject(TextElementContract.text, on: "TextField")]) { s in
                let secret = State(wrappedValue: "")
                s.start { VStack { TextField(secret.projectedValue).isPassword(true).id("field") } }
                let field = try s.element("field")
                s.expect(try s.held(TextFieldContract.isPassword, on: field), true)

                try s.perform(.type("hunter2"), on: field)
                s.settle { secret.wrappedValue == "hunter2" }
                s.expect(secret.wrappedValue, "hunter2", "a password's words reach the state as any field's")
            },
            MemberCases.holds(TextFieldContract.isPassword, on: "TextField", false, then: true),
            MemberCases.holds(TextFieldContract.showsClearButton, on: "TextField", true, then: false),
        ]
    }
}
