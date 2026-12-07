// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `ShortcutElementContract` on a host: the keys an element is given choose it from the keyboard - a toggle's turn it
/// as a click does - unless it is out of reach or a field is being typed into; it holds the keys the tree gives it
/// and changes it to, on every element wearing the tier.
@_spi(Host) public enum ShortcutElementFamily: ConformanceFamily {
    public static let name = "ShortcutElement"

    public static var cases: [ConformanceCase] {
        [
            MemberCases.holds(
                ShortcutElementContract.keyboardShortcut, on: "Button", KeyboardShortcut("s"),
                then: KeyboardShortcut(.return, modifiers: [.primary, .shift])),
            ConformanceCase("Button.aShortcutPressesTheButton", proves: [
                VerdictSubject(ShortcutElementContract.keyboardShortcut, on: ButtonContract.self),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let heard = Received<String>()
                s.start {
                    VStack {
                        Button("Save") { heard.values.append("save") }.keyboardShortcut("s").id("save")
                        Button("Open") { heard.values.append("open") }.keyboardShortcut("o").isEnabled(false)
                            .id("open")
                        Button("One") { heard.values.append("one") }.keyboardShortcut("1", modifiers: [])
                            .id("one")
                    }
                }

                try s.perform(.pressKeys(KeyboardShortcut("s")), on: s.element("save"))
                s.settle { heard.values == ["save"] }
                s.expect(heard.values, ["save"], "the shortcut presses its button")

                try s.perform(.pressKeys(KeyboardShortcut("o")), on: s.element("open"))
                s.expect(heard.values, ["save"], "a disabled button's shortcut presses nothing")

                try s.perform(.pressKeys(KeyboardShortcut("1", modifiers: [])), on: s.element("one"))
                s.settle { heard.values == ["save", "one"] }
                s.expect(heard.values, ["save", "one"], "a key held with nothing is a shortcut too")
            },
            ConformanceCase("Button.aBareShortcutGivesWayToAFieldBeingTypedInto", proves: [
                VerdictSubject(ShortcutElementContract.keyboardShortcut, on: ButtonContract.self),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self), VerdictSubject(FocusElementContract.focus, on: "TextField")]) { s in
                let heard = Received<String>()
                s.start {
                    VStack {
                        TextField("").id("field")
                        Button("One") { heard.values.append("one") }.keyboardShortcut("1", modifiers: [])
                            .id("one")
                    }
                }
                let field = try s.element("field")

                try s.perform(.focus, on: field)
                try s.settle { try s.focused(field) }
                try s.perform(.pressKeys(KeyboardShortcut("1", modifiers: [])), on: s.element("one"))
                s.turn()
                s.expect(heard.values, [], "the key is the field's, the button stays as it was")
            },
        ] + Specimens.forms[ToggleContract.name, default: []].map(turns)
            + (ButtonFamily.written + ItemElementCases.written).proving(ShortcutElementContract.self)
    }

    /// A toggle standing as `specimen` - one of its forms: its shortcut turns it as a click does, against what it shows
    /// now whoever turned it last, its control holding the turn and the turn heard once; a disabled one's turns
    /// nothing.
    @MainActor static func turns(_ specimen: String) -> ConformanceCase {
        let form = ToggleKind.allCases.first { Specimens.name(ToggleContract.kind, $0) == specimen } ?? .automatic
        return ConformanceCase("\(specimen).aShortcutTurnsTheToggle", proves: [
            VerdictSubject(ShortcutElementContract.keyboardShortcut, on: specimen),
        ], needs: [
            VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
            VerdictSubject(ToggleElementContract.isOn, on: specimen),
            VerdictSubject(ToggleElementContract.toggled, on: specimen),
        ]) { s in
            let on = State(wrappedValue: false)
            let heard = Received<Bool>()
            s.start {
                VStack {
                    Toggle("Ruler", isOn: on.projectedValue).kind(form).keyboardShortcut("r")
                        .onToggled { heard.values.append($0) }.id("ruler")
                    Toggle("Grid", isOn: false).kind(form).keyboardShortcut("g").isEnabled(false).id("grid")
                    Button("On") { on.wrappedValue = true }.id("on")
                }
            }
            let ruler = try s.element("ruler")

            try s.perform(.pressKeys(KeyboardShortcut("r")), on: ruler)
            s.settle { on.wrappedValue }
            s.expect(on.wrappedValue, true, "the shortcut turns it on")
            try s.settle { try s.held(ToggleElementContract.isOn, on: ruler) == true }
            s.expect(try s.held(ToggleElementContract.isOn, on: ruler), true, "its control holds the turn")

            try s.perform(.toggle, on: ruler)
            s.settle { !on.wrappedValue }
            try s.perform(.activate, on: s.element("on"))
            try s.settle { try s.held(ToggleElementContract.isOn, on: ruler) == true }

            try s.perform(.pressKeys(KeyboardShortcut("r")), on: ruler)
            s.settle { !on.wrappedValue }
            s.expect(on.wrappedValue, false, "turned by the hand, then on by the program: the shortcut turns it off")
            try s.settle { try s.held(ToggleElementContract.isOn, on: ruler) == false }
            s.expect(try s.held(ToggleElementContract.isOn, on: ruler), false, "its control holds the turn")
            s.expect(heard.values, [true, false, false], "each turn heard once - by the keys, the hand, the keys")

            let grid = try s.element("grid")
            try s.perform(.pressKeys(KeyboardShortcut("g")), on: grid)
            s.turn()
            s.expect(try s.held(ToggleElementContract.isOn, on: grid), false, "a disabled toggle's shortcut turns nothing")
        }
    }
}
