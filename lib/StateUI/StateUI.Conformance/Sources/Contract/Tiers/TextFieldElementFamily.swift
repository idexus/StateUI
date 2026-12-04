// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `TextFieldElementContract` on a host, on a field of each kind: it hides its words and still hears them as typed,
/// and it holds whether it shows the button that empties it.
@_spi(Host) public enum TextFieldElementFamily: ConformanceFamily {
    public static let name = "TextFieldElement"

    public static var cases: [ConformanceCase] {
        TextFieldKind.allCases.flatMap { kind -> [ConformanceCase] in
            let element = kind.contract.nodeType.name
            return [
                ConformanceCase("\(element).aPasswordsWordsAreHeardAsTyped", proves: [
                    VerdictSubject(TextFieldElementContract.isPassword, on: kind.contract),
                ], needs: [VerdictSubject(TextElementContract.text, on: kind.contract)]) { s in
                    let secret = State(wrappedValue: "")
                    s.start { VStack { TextField(secret.projectedValue).kind(kind).isPassword(true).id("field") } }
                    let field = try s.element("field")
                    s.expect(try s.held(TextFieldElementContract.isPassword, on: field), true)

                    try s.perform(.type("hunter2"), on: field)
                    s.settle { secret.wrappedValue == "hunter2" }
                    s.expect(secret.wrappedValue, "hunter2", "a password's words reach the state as any field's")
                },
                MemberCases.holds(TextFieldElementContract.isPassword, on: element, false, then: true),
                MemberCases.holds(TextFieldElementContract.showsClearButton, on: element, true, then: false),
            ]
        }
    }
}
