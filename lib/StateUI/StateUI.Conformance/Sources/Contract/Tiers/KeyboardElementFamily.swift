// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `KeyboardElementContract` on a host: the keys a field takes reach it while it holds the keyboard, before it types
/// with them or a shortcut acts on them, and stop there - a field not holding the keyboard hears none; each case made
/// for every element wearing the tier.
@_spi(Host) public enum KeyboardElementFamily: ConformanceFamily {
    public static let name = "KeyboardElement"

    public static var cases: [ConformanceCase] {
        Specimens.wearing(KeyboardElementContract.self).flatMap {
            $0 == SplitDividerContract.name ? [adjustsTheDivider] : [keyed($0), moving($0), keyedAnew($0)]
        }
            + [keyedOnlyHoldingTheKeyboard, keyedBeforeTheShortcut, keyedInASheetOverAStack]
    }

    /// `element`'s specimen wearing `worn`, a view 80 by 40 as its page's content.
    @MainActor
    static func standing(_ element: String, _ worn: [any Worn]) -> AnyView {
        Specimens.view(element, [Write(VisualElementContract.width, 80), Write(VisualElementContract.height, 40)] + worn)
    }

    /// The specimen standing, given the keyboard as the user gives it.
    @MainActor
    static func holding(_ s: CaseHarness, _ element: String) throws -> MountedElement {
        let view = try s.specimen(element)
        try s.perform(.focus, on: view)
        try s.settle { try s.focused(view) }
        return view
    }

    /// The keys a field takes reach it while it holds the keyboard, and a key it does not take, or one held with the
    /// platform's own key, does not.
    @MainActor
    static func keyed(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).hearsTheKeysItTakes", proves: [
            VerdictSubject(KeyboardElementContract.keyPressed, on: element), VerdictSubject(KeyboardElementContract.keysTaken, on: element),
        ], needs: [VerdictSubject(FocusElementContract.focus, on: element)]) { s in
            let heard = Received<Key>()
            s.start {
                standing(element, [
                    Write(KeyboardElementContract.keysTaken, [Key.escape, .f5]),
                    HearTwo(KeyboardElementContract.keyPressed) { key, _ in heard.values.append(key) },
                ])
            }
            let view = try holding(s, element)

            try s.perform(.pressKeys(KeyboardShortcut(.escape, modifiers: [])), on: view)
            s.settle { heard.values == [.escape] }
            s.expect(heard.values, [.escape], "a key it takes")
            try s.perform(.pressKeys(KeyboardShortcut(.f6, modifiers: [])), on: view)
            try s.perform(.pressKeys(KeyboardShortcut(.f5, modifiers: [.primary])), on: view)
            s.turn()
            s.expect(heard.values, [.escape], "a key it does not take, and one held with the platform's own key")
            try s.perform(.pressKeys(KeyboardShortcut(.f5, modifiers: [])), on: view)
            s.settle { heard.values == [.escape, .f5] }
            s.expect(heard.values, [.escape, .f5])
        }
    }

    /// The keys a field takes change while it stands: a key it comes to take reaches it from then on, and one it stops
    /// taking no more. F5, taken throughout, follows each Escape, so a wait for it waits for the Escape before.
    @MainActor
    static func keyedAnew(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).hearsTheKeysItTakesAsTheyChange", proves: [
            VerdictSubject(KeyboardElementContract.keyPressed, on: element), VerdictSubject(KeyboardElementContract.keysTaken, on: element),
        ], needs: [VerdictSubject(FocusElementContract.focus, on: element)]) { s in
            let (taking, heard) = (State(wrappedValue: false), Received<Key>())
            s.start {
                standing(element, [
                    Write(KeyboardElementContract.keysTaken, taking.wrappedValue ? [Key.escape, .f5] : [.f5]),
                    HearTwo(KeyboardElementContract.keyPressed) { key, _ in heard.values.append(key) },
                ])
            }
            let view = try holding(s, element)
            let press = { (key: Key) in try s.perform(.pressKeys(KeyboardShortcut(key, modifiers: [])), on: view) }

            try press(.escape)
            try press(.f5)
            s.settle { heard.values == [.f5] }
            s.expect(heard.values, [.f5], "a key it takes none of, and then one it takes")
            taking.wrappedValue = true
            s.turn()
            try press(.escape)
            try press(.f5)
            s.settle { heard.values.count == 3 }
            s.expect(heard.values, [.f5, .escape, .f5], "the key it came to take")
            taking.wrappedValue = false
            s.turn()
            try press(.escape)
            try press(.f5)
            s.settle { heard.values.count == 4 }
            s.expect(heard.values, [.f5, .escape, .f5, .f5], "and no more once it stops taking it")
        }
    }

    /// The keys moving through a page - Tab, Space, Home, End, Page Up and Page Down - reach the field taking them,
    /// and Tab held with Shift reaches it told apart from Tab alone.
    @MainActor
    static func moving(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).hearsTheKeysMovingThroughAPage", proves: [
            VerdictSubject(KeyboardElementContract.keyPressed, on: element),
            VerdictSubject(KeyboardElementContract.keysTaken, on: element),
        ], needs: [VerdictSubject(FocusElementContract.focus, on: element)]) { s in
            let names: [Key: String] = [
                .tab: "tab", .space: "space", .home: "home", .end: "end", .pageUp: "pageUp", .pageDown: "pageDown",
            ]
            let heard = Received<String>()
            s.start {
                standing(element, [
                    Write(KeyboardElementContract.keysTaken, Array(names.keys)),
                    HearTwo(KeyboardElementContract.keyPressed) { key, held in
                        heard.values.append((names[key] ?? "?") + (held.contains(.shift) ? " with shift" : ""))
                    },
                ])
            }
            let view = try holding(s, element)

            let pressed: [(Key, KeyModifiers)] = [
                (.tab, .shift), (.tab, []), (.space, []), (.home, []), (.end, []), (.pageUp, []), (.pageDown, []),
            ]
            for (key, held) in pressed {
                try s.perform(.pressKeys(KeyboardShortcut(key, modifiers: held)), on: view)
            }
            let expected = ["tab with shift", "tab", "space", "home", "end", "pageUp", "pageDown"]
            s.settle { heard.values == expected }
            s.expect(heard.values, expected)
        }
    }

    /// A field hears its keys only while it holds the keyboard: with another field holding it, a key the first takes
    /// reaches it not, and it does once the first holds the keyboard. F6, the other field's, follows F5 there, so a
    /// wait for it waits for the F5 before.
    @MainActor
    static var keyedOnlyHoldingTheKeyboard: ConformanceCase {
        ConformanceCase("aFieldHearsItsKeysOnlyHoldingTheKeyboard", proves: [
            VerdictSubject(KeyboardElementContract.keyPressed, on: "TextField"),
        ], needs: [VerdictSubject(FocusElementContract.focus, on: "TextField")]) { s in
            let (heard, others) = (Received<Key>(), Received<Key>())
            s.start {
                VStack {
                    TextField("").width(200).onKeyPressed([.f5]) { heard.values.append($0.key) }.id("taking")
                    TextField("").width(200).onKeyPressed([.f6]) { others.values.append($0.key) }.id("other")
                }
            }
            let (taking, other) = (try s.element("taking"), try s.element("other"))

            try s.perform(.focus, on: other)
            try s.settle { try s.focused(other) }
            try s.perform(.pressKeys(KeyboardShortcut(.f5, modifiers: [])), on: other)
            try s.perform(.pressKeys(KeyboardShortcut(.f6, modifiers: [])), on: other)
            s.settle { others.values == [.f6] }
            s.turn()
            s.expect(heard.values, [], "the other field holds the keyboard")
            try s.perform(.focus, on: taking)
            try s.settle { try s.focused(taking) }
            try s.perform(.pressKeys(KeyboardShortcut(.f5, modifiers: [])), on: taking)
            s.settle { heard.values == [.f5] }
            s.expect(heard.values, [.f5], "it holds the keyboard")
        }
    }

    /// A key the field holding the keyboard takes is its own before it is a shortcut's: Escape beside a button whose
    /// role gives it Escape reaches the field, and the button stays.
    @MainActor
    static var keyedBeforeTheShortcut: ConformanceCase {
        ConformanceCase("aKeyTheFieldTakesIsNoShortcuts", proves: [
            VerdictSubject(KeyboardElementContract.keyPressed, on: "TextField"),
        ], needs: [
            VerdictSubject(FocusElementContract.focus, on: "TextField"), VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
        ]) { s in
            let heard = Received<String>()
            s.start {
                VStack {
                    TextField("").width(200).onKeyPressed([.escape, .f5]) { heard.values.append("field \($0.key == .escape)") }.id("field")
                    Button("Cancel") { heard.values.append("cancel") }.role(.cancel)
                }
            }
            let field = try s.element("field")

            try s.perform(.focus, on: field)
            try s.settle { try s.focused(field) }
            try s.perform(.pressKeys(KeyboardShortcut(.escape, modifiers: [])), on: field)
            try s.perform(.pressKeys(KeyboardShortcut(.f5, modifiers: [])), on: field)
            s.settle { heard.values.count >= 2 }
            s.expect(heard.values, ["field true", "field false"], "the field takes Escape; the button's role does not press it")
        }
    }

    /// A key reaches the field holding the keyboard in a sheet over a navigation stack - a sheet the stack keeps
    /// apart from its pages - as it reaches one on a page.
    @MainActor
    static var keyedInASheetOverAStack: ConformanceCase {
        ConformanceCase("aKeyReachesTheFieldHoldingTheKeyboardInASheetOverAStack", proves: [
            VerdictSubject(KeyboardElementContract.keyPressed, on: "TextField"),
        ], needs: [
            VerdictSubject(SheetContract.self), VerdictSubject(NavigationStackContract.self),
            VerdictSubject(FocusElementContract.focus, on: "TextField"),
        ]) { s in
            let heard = Received<Key>()
            let shows = State(wrappedValue: false)
            s.start {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    Text("Under")
                } destination: { _ in
                    Text("Next")
                }
                .sheet(isPresented: shows.projectedValue) {
                    VStack {
                        TextField("")
                            .width(200)
                            .onKeyPressed([.upArrow]) { heard.values.append($0.key) }
                            .id("field")
                    }
                    .padding(24)
                }
            }
            shows.wrappedValue = true
            try s.settle { try s.isShown("field") }
            let field = try s.element("field")

            try s.perform(.focus, on: field)
            try s.settle { try s.focused(field) }
            try s.perform(.pressKeys(KeyboardShortcut(.upArrow, modifiers: [])), on: field)
            s.settle { heard.values == [.upArrow] }
            s.expect(heard.values, [.upArrow], "the field in the sheet holds the keyboard, so its arrow reaches it")
        }
    }
}
