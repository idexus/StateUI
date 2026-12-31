// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A row whose content a state takes away and gives back.
private struct ContentRow: View {
    let form: ContentHolder
    let holds: State<Bool>
    let heard: Received<String>

    var body: some View {
        VStack {
            if holds.wrappedValue {
                form.control(
                    "Account", id: "row", action: { heard.values.append("opened") },
                    entry: { heard.values.append("entry") }
                ) { Text("My account").id("words") }
            } else {
                form.words(
                    "Account", id: "row", action: { heard.values.append("opened") }, entry: { heard.values.append("entry") })
            }
        }
        .alignment(horizontal: .start)
    }
}

/// `ControlContentElementContract` on a host: a control showing content shows it as the tree says - a part of it
/// following the control's press, with the content standing - is named by its words with its content out of a
/// screen reader's way, and shows its words again once the content goes, its action and its menu its own both
/// ways; each case for a button and a button with a menu apart.
@_spi(Host) public enum ControlContentElementFamily: ConformanceFamily {
    public static let name = "ControlContentElement"

    private static let shows = VerdictSubject(ControlContentElementContract.showsContent, on: ButtonContract.self)
    private static let element = ButtonContract.nodeType.name

    public static var cases: [ConformanceCase] {
        ContentHolder.allCases.flatMap { [follows($0), named($0), gone($0)] } + ToggleContentCases.showing
            + LinkContentCases.showing + [inPlaceOfItsPicture, inPlaceOfATogglesPicture]
    }

    /// The content stands in place of the control's words and its picture: a button holding content shows no picture
    /// of its own beside it. A plain button's picture beside it says the picture is read at all. (In a menu the same
    /// button is the menu's entry, its words and its picture - the core's projection, proved there.)
    @MainActor
    static var inPlaceOfItsPicture: ConformanceCase {
        ConformanceCase("Button.itsContentStandsInPlaceOfItsPicture", proves: [shows], needs: [
            VerdictSubject(IconElementContract.icon, on: ButtonContract.self),
        ]) { s in
            s.start {
                VStack {
                    Button {} label: {
                        Label("Account", icon: "test_dot.png")
                    } content: { Text("My account").id("words") }.id("row")
                    Button {} label: { Label("Plain", icon: "test_dot.png") }.id("plain")
                }
                .alignment(horizontal: .start)
            }
            let (row, plain) = (try s.element("row"), try s.element("plain"))
            try s.settle { try s.place(of: s.element("words")).width > 0 }
            try s.settle { try s.held(IconElementContract.icon, on: plain) == "test_dot.png" }
            s.expect(try s.held(IconElementContract.icon, on: plain), "test_dot.png", "a plain button's picture is read")
            s.expect(try s.held(IconElementContract.icon, on: row), nil, "no picture of its own beside its content")
        }
    }

    /// A toggle's button holding content shows no picture of its own beside it, as a button does; a plain toggle's
    /// button's picture beside it says the picture is read at all.
    @MainActor
    static var inPlaceOfATogglesPicture: ConformanceCase {
        ConformanceCase("Toggle.itsContentStandsInPlaceOfItsPicture", proves: [
            VerdictSubject(ControlContentElementContract.showsContent, on: ToggleContract.self),
        ], needs: [
            VerdictSubject(IconElementContract.icon, on: ToggleContract.self),
        ]) { s in
            s.start {
                VStack {
                    Toggle(isOn: true) { Label("Lock", icon: "test_dot.png") } content: { Text("Locked").id("words") }.kind(.button).id("row")
                    Toggle(isOn: true) { Label("Plain", icon: "test_dot.png") }.kind(.button).id("plain")
                }
                .alignment(horizontal: .start)
            }
            let (row, plain) = (try s.element("row"), try s.element("plain"))
            try s.settle { try s.place(of: s.element("words")).width > 0 }
            try s.settle { try s.held(IconElementContract.icon, on: plain) == "test_dot.png" }
            s.expect(try s.held(IconElementContract.icon, on: plain), "test_dot.png", "a plain toggle's picture is read")
            s.expect(try s.held(IconElementContract.icon, on: row), nil, "no picture of its own beside its content")
        }
    }

    /// A part of the content wears its look in its control's press and its own again once let go.
    @MainActor
    static func follows(_ form: ContentHolder) -> ConformanceCase {
        ConformanceCase(form.name("aPartFollowsItsControlsPress", of: element), proves: [shows], needs: [
            VerdictSubject(PressElementContract.pressed, on: ButtonContract.self),
            VerdictSubject(PressElementContract.released, on: ButtonContract.self),
            VerdictSubject(VisualElementContract.opacity, on: TextContract.self),
        ]) { s in
            let mark = Text(">").id("part").controlState(.pressed, of: Button.self) { $0.opacity(0.5) }
            s.start {
                VStack {
                    form.control("Account", id: "row") {
                        VStack {
                            Text("My account").id("words")
                            mark
                        }
                    }
                }
                .alignment(horizontal: .start)
            }
            let (row, part) = (try s.element("row"), try s.element("part"))
            try s.settle { try s.place(of: part).width > 0 }
            let at = Point(x: 4, y: 4)

            try s.perform(.pressDown(at: at), on: row)
            // A toolkit keeps an opacity in a single-precision number or in eight bits: half, as near as it holds it.
            try s.settle { abs((try s.held(VisualElementContract.opacity, on: part) ?? 1) - 0.5) < 0.01 }
            s.expect(try s.held(VisualElementContract.opacity, on: part), 0.5, within: 0.01, "the part in its control's press")
            s.expect(try s.place(of: s.element("words")).width > 0, true, "the content standing")

            try s.perform(.lift(at: at), on: row)
            try s.settle { try s.held(VisualElementContract.opacity, on: part) == 1 }
            s.expect(try s.held(VisualElementContract.opacity, on: part), 1, "let go, its own look")
        }
    }

    /// The control's words name it, its content out of a screen reader's way with all it holds.
    @MainActor
    static func named(_ form: ContentHolder) -> ConformanceCase {
        ConformanceCase(form.name("itsWordsNameItWithItsContentOutOfAReadersWay", of: element), proves: [shows], needs: [
            VerdictSubject(VisualElementContract.accessibilityLabel, on: ButtonContract.self),
            VerdictSubject(VisualElementContract.accessibilityPresence, on: StackContract.self),
        ]) { s in
            s.start {
                VStack {
                    form.control("Account", id: "row") {
                        VStack {
                            Text("My account")
                            Text("Manage your profile")
                        }
                        .id("content")
                    }
                }
                .alignment(horizontal: .start)
            }
            let (row, content) = (try s.element("row"), try s.element("content"))
            try s.settle { try s.place(of: content).width > 0 }
            try s.settle { try s.held(VisualElementContract.accessibilityLabel, on: row) == "Account" }
            s.expect(try s.held(VisualElementContract.accessibilityLabel, on: row), "Account", "its words name it")
            s.expect(try s.held(VisualElementContract.accessibilityPresence, on: content), .hiddenWithContents,
                     "its content out of a reader's way with all it holds")
        }
    }

    /// Content gone, the control shows its words; given back, its content stands again - its action and its menu
    /// its own both ways.
    @MainActor
    static func gone(_ form: ContentHolder) -> ConformanceCase {
        ConformanceCase(form.name("contentGoneTheControlShowsItsWords", of: element), proves: [shows], needs: [
            VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
            VerdictSubject(TextElementContract.text, on: ButtonContract.self),
        ] + form.needs) { s in
            let holds = State(wrappedValue: true)
            let heard = Received<String>()
            // What the control answers by: its own click.
            let answer = "opened"
            let ask: @MainActor () throws -> Void = {
                if form != .button { s.expect(try s.buttonMenu(of: s.element("row")), "Entry", "its menu its own") }
                try s.perform(.activate, on: s.element("row"))
            }
            s.start { ContentRow(form: form, holds: holds, heard: heard) }
            guard try s.waitForPlacement(of: s.element("words")) else { return }
            try ask()
            s.settle { heard.values == [answer] }
            s.expect(heard.values, [answer], "its action with content")

            holds.wrappedValue = false
            try s.settle { try !s.isShown("words") }
            try s.settle { try s.held(TextElementContract.text, on: s.element("row")) == "Account" }
            s.expect(try s.held(TextElementContract.text, on: s.element("row")), "Account", "its words again")
            // The control made anew answers once it stands: no hand reaches one before that.
            guard try s.waitForPlacement(of: s.element("row")) else { return }
            try ask()
            s.settle { heard.values == [answer, answer] }
            s.expect(heard.values, [answer, answer], "and its action still")

            holds.wrappedValue = true
            try s.settle { try s.isShown("words") }
            try s.waitForPlacement(of: s.element("words"))
        }
    }
}
