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
                        Button("Play") { heard.values.append("play") }.keyboardShortcut(.space, modifiers: [])
                            .id("play")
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

                try s.perform(.pressKeys(KeyboardShortcut(.space, modifiers: [])), on: s.element("play"))
                s.settle { heard.values == ["save", "one", "play"] }
                s.expect(heard.values, ["save", "one", "play"], "Space alone too, no field holding the keyboard")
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
                        Button("Play") { heard.values.append("play") }.keyboardShortcut(.space, modifiers: [])
                            .id("play")
                    }
                }
                let field = try s.element("field")

                try s.perform(.focus, on: field)
                try s.settle { try s.focused(field) }
                try s.perform(.pressKeys(KeyboardShortcut("1", modifiers: [])), on: s.element("one"))
                try s.perform(.pressKeys(KeyboardShortcut(.space, modifiers: [])), on: s.element("play"))
                s.turn()
                s.expect(heard.values, [], "the keys are the field's - Space writes one too - the buttons stay as they were")
            },
            ConformanceCase("Button.aBareKeyThatTypesNothingPressesItWhileAnEditorHoldsTheKeyboard", proves: [
                VerdictSubject(ShortcutElementContract.keyboardShortcut, on: ButtonContract.self),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self), VerdictSubject(FocusElementContract.focus, on: "TextEditor")]) { s in
                let heard = Received<String>()
                s.start {
                    VStack {
                        TextEditor("").id("editor")
                        Button("Restore") { heard.values.append("restore") }.keyboardShortcut(.escape, modifiers: [])
                            .id("restore")
                    }
                }
                let editor = try s.element("editor")

                try s.perform(.focus, on: editor)
                try s.settle { try s.focused(editor) }
                try s.perform(.pressKeys(KeyboardShortcut(.escape, modifiers: [])), on: s.element("restore"))
                s.settle { heard.values == ["restore"] }
                s.expect(heard.values, ["restore"], "Escape writes nothing in the editor: it presses the button")
            },
            nearestTheKeyboard(secondEnabled: true),
            nearestTheKeyboard(secondEnabled: false),
        ] + Specimens.forms[ToggleContract.name, default: []].map(turns)
            + (ButtonFamily.written + ItemElementCases.written).proving(ShortcutElementContract.self)
    }

    /// Two panels, each a field and a button stating the same shortcut: pressed with the keyboard in a panel, the
    /// shortcut presses that panel's button - the one nearest the keyboard - and, that one disabled
    /// (`secondEnabled` false), presses nothing rather than the other panel's. Each press is followed by a mark both
    /// panels state, heard once it has come: a press's effect, however late its keys, stands before it.
    /// Design: docs/design/types/keyboard.md#in-a-window
    @MainActor static func nearestTheKeyboard(secondEnabled: Bool) -> ConformanceCase {
        let name = secondEnabled ? "aShortcutStatedTwiceActsNearestTheKeyboard" : "aDisabledShortcutNearestTheKeyboardStopsIt"
        return ConformanceCase("Button.\(name)", proves: [
            VerdictSubject(ShortcutElementContract.keyboardShortcut, on: ButtonContract.self),
        ], needs: [
            VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
            VerdictSubject(FocusElementContract.focus, on: "TextField"),
        ]) { s in
            let heard = Received<String>()
            let (save, mark) = (KeyboardShortcut("s"), KeyboardShortcut("m"))
            s.start {
                HStack {
                    ForEach(["first", "second"], id: \.self) { panel in
                        VStack {
                            TextField("").id("\(panel).field")
                            Button("Save \(panel)") { heard.values.append(panel) }.keyboardShortcut("s")
                                .isEnabled(panel == "first" || secondEnabled).id("\(panel).save")
                            Button("Mark \(panel)") { heard.values.append("mark") }.keyboardShortcut("m")
                        }
                    }
                }
            }
            /// What a press of the shortcut with the keyboard in `panel`'s field did, once its mark has come.
            @MainActor func pressed(in panel: String) throws -> [String] {
                let field = try s.element("\(panel).field")
                try s.perform(.focus, on: field)
                try s.settle { try s.focused(field) }
                heard.values.removeAll()
                try s.perform(.pressKeys(save), on: field)
                try s.perform(.pressKeys(mark), on: field)
                s.settle { heard.values.contains("mark") }
                return heard.values.filter { $0 != "mark" }
            }

            s.expect(try pressed(in: "second"), secondEnabled ? ["second"] : [],
                     secondEnabled ? "the panel holding the keyboard saves"
                         : "the nearest, disabled, stops the shortcut short of the other panel")
            s.expect(try pressed(in: "first"), ["first"], "the keyboard moved, the other panel saves")
        }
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
