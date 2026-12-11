// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `ButtonContract` on a host: each click heard once, a press heard as it goes down and as it is let go, the
/// button's icon, where it stands, how far from the words, and how the words break, the keyboard's shortcut
/// pressing it, its role - drawn, and its key pressing it - and a style that leaves it taking its look along.
@_spi(Host) public enum ButtonFamily: ConformanceFamily {
    public static let name = "Button"

    public static var cases: [ConformanceCase] { written.proving(ButtonContract.self) }

    /// Every case written for the element: its own members, and its tiers' a tier's family takes up.
    @MainActor static var written: [ConformanceCase] {
        [
            MemberCases.standsAlone("Button"),
            MemberCases.holds(IconPlacementElementContract.iconSide, on: "Button", .start, then: .top, with: [
                Write(TextElementContract.text, "Go"), Write(IconElementContract.icon, "test_dot.png"),
            ]),
            MemberCases.holds(IconPlacementElementContract.iconSpacing, on: "Button", 4, then: 12, with: [
                Write(TextElementContract.text, "Go"), Write(IconElementContract.icon, "test_dot.png"),
            ]),
            // A platform's glyph alone, in a button taller than either size: the icon stands in the size written,
            // not in the button's room.
            MemberCases.holds(IconPlacementElementContract.iconSize, on: "Button", 14, then: 22, with: [
                Write(TextElementContract.text, "Go"), Write(IconElementContract.icon, ImageSource.info),
                Write(TextAndIconElementContract.shows, TextAndIconShown.iconOnly), Write(VisualElementContract.height, 60.0),
            ]),
            MemberCases.holds(ButtonContract.role, on: "Button", .primary, then: .destructive,
                          with: [Write(TextElementContract.text, "Go")]),
            // A button is the platform's button where it says no kind, and its link where it says so - unless its
            // click or its arrow opens a menu, which makes it the platform's menu button in either.
            ConformanceCase("aButtonIsMadeAsTheFormItsKindSays", proves: [
                VerdictSubject(ButtonContract.kind),
            ]) { s in
                s.start {
                    VStack {
                        Button("Unsaid") {}.id("unsaid")
                        Button("Button") {}.kind(.button).id("button")
                        Button("Link") {}.kind(.link).id("link")
                        Menu("Menu") { Button("Entry") {} }.id("menu")
                        Button("Split") {}.kind(.link).menu { Button("Entry") {} }.id("split")
                    }
                }
                s.expect(try s.held(ButtonContract.kind, on: s.element("unsaid")), .button, "none said, the platform's button")
                s.expect(try s.held(ButtonContract.kind, on: s.element("button")), .button, "a button said")
                s.expect(try s.held(ButtonContract.kind, on: s.element("link")), .link, "a link said")
                s.expect(try s.held(ButtonContract.kind, on: s.element("menu")), .button, "a menu's button")
                s.expect(try s.held(ButtonContract.kind, on: s.element("split")), .button,
                         "a link said beside a menu of its own: the platform's split button")
            },
            // Another kind is another control: written again in the other form the button is made anew, and its
            // click is heard in either.
            ConformanceCase("anotherKindMakesTheButtonAnew", proves: [
                VerdictSubject(ButtonContract.kind),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let form = State(wrappedValue: ButtonKind.button)
                let heard = Received<String>()
                s.start {
                    VStack {
                        Button("Open") { heard.values.append("\(form.wrappedValue)") }.kind(form.wrappedValue).id("open")
                        Button("As a link") { form.wrappedValue = .link }.id("change")
                    }
                }
                try s.perform(.activate, on: s.element("open"))
                s.settle { heard.values == ["button"] }
                try s.perform(.activate, on: s.element("change"))
                try s.settle { try s.held(ButtonContract.kind, on: s.element("open")) == .link }
                s.expect(try s.held(ButtonContract.kind, on: s.element("open")), .link, "made anew as a link")
                try s.perform(.activate, on: s.element("open"))
                s.settle { heard.values == ["button", "link"] }
                s.expect(heard.values, ["button", "link"], "its click heard in either form")
            },
            // A link is a button holding an address: chosen, it opens it before its click is heard, in a link's form
            // and standing as the platform's button.
            ConformanceCase("aLinkOpensItsAddressBeforeItsClickIsHeard", proves: [
                VerdictSubject(ButtonContract.address),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let heard = Received<[String]>()
                s.start {
                    VStack {
                        Link("Swift", address: "https://www.swift.org/about")
                            .onClicked { heard.values.append((try? s.launched()) ?? ["threw"]) }.id("link")
                        Link("Blog", address: "https://www.swift.org/blog").kind(.button)
                            .onClicked { heard.values.append((try? s.launched()) ?? ["threw"]) }.id("button")
                    }
                }
                s.expect(try s.held(ButtonContract.kind, on: s.element("link")), .link, "a link is the platform's link")
                s.expect(try s.held(ButtonContract.kind, on: s.element("button")), .button, "and its button where it says so")
                try s.perform(.activate, on: s.element("link"))
                try s.settle { try s.launched() == ["https://www.swift.org/about"] && heard.values.count == 1 }
                s.expect(heard.values, [["https://www.swift.org/about"]], "its address opened before its click was heard")
                try s.perform(.activate, on: s.element("button"))
                try s.settle { try s.launched().count == 2 && heard.values.count == 2 }
                s.expect(try s.launched(), ["https://www.swift.org/about", "https://www.swift.org/blog"],
                         "a link standing as a button opens its address too")
            },
            ConformanceCase("aChosenLinkOpensItsAddress", proves: [
                VerdictSubject(ButtonContract.address),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                s.start { VStack { Link("Swift", address: "https://www.swift.org/about").id("link") } }

                try s.perform(.activate, on: s.element("link"))
                try s.settle { try s.launched() == ["https://www.swift.org/about"] }
                s.expect(try s.launched(), ["https://www.swift.org/about"], "its address opened")
            },
            // In a menu a link is the menu's command: chosen, it opens its address, then its handler hears it.
            ConformanceCase("aLinkInAMenuOpensItsAddress", proves: [
                VerdictSubject(ButtonContract.address),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: "MenuItem")]) { s in
                let heard = Received<Bool>()
                s.start {
                    VStack {
                        Menu("Help") {
                            Link("Swift", address: "https://www.swift.org/about")
                                .onClicked { heard.values.append(true) }
                                .id("link")
                        }
                    }
                }

                try s.perform(.activate, on: s.element("link"))
                try s.settle { try s.launched() == ["https://www.swift.org/about"] && !heard.values.isEmpty }
                s.expect(try s.launched(), ["https://www.swift.org/about"], "its address opened from the menu")
                s.expect(heard.values, [true], "and its handler ran once")
            },
            // An empty address opens nothing, wherever the link stands - on a page, or in a menu as on a bar, both the
            // command a launch opens - and its click is heard still; a link after them opens its own, alone.
            ConformanceCase("aLinkHoldingAnEmptyAddressOpensNothing", proves: [
                VerdictSubject(ButtonContract.address),
            ], needs: [
                VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
                VerdictSubject(ClickElementContract.clicked, on: "MenuItem"),
            ]) { s in
                let heard = Received<String>()
                s.start {
                    VStack {
                        Link("Page", address: "").onClicked { heard.values.append("page") }.id("page")
                        Menu("Help") { Link("Menu", address: "").onClicked { heard.values.append("menu") }.id("menu") }
                        Link("Swift", address: "https://www.swift.org/about").onClicked { heard.values.append("after") }
                            .id("after")
                    }
                }

                for link in ["page", "menu"] { try s.perform(.activate, on: s.element(link)) }
                s.settle { heard.values.count == 2 }
                // A launch after them lands in order: once it stands, theirs had their turn.
                try s.perform(.activate, on: s.element("after"))
                try s.settle { try !s.launched().isEmpty && heard.values.count == 3 }
                s.expect(Set(heard.values.prefix(2)), ["page", "menu"], "its click heard wherever it stands")
                s.expect(try s.launched(), ["https://www.swift.org/about"], "and nothing opened but the link after them")
            },
            ConformanceCase("aDisabledLinkOpensNothing", proves: [
                VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self), VerdictSubject(ButtonContract.address),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let heard = Received<Bool>()
                s.start {
                    VStack {
                        Link("Swift", address: "https://www.swift.org/about")
                            .isEnabled(false)
                            .onClicked { heard.values.append(true) }
                            .id("link")
                        Button("After") { heard.values.append(false) }.id("after")
                    }
                }

                try s.perform(.activate, on: s.element("link"))
                // A click on the button after it lands in order: once it is heard, the link's had its turn.
                try s.perform(.activate, on: s.element("after"))
                s.settle { !heard.values.isEmpty }
                s.expect(heard.values, [false], "the disabled link's handler never ran")
                s.expect(try s.launched(), [], "and its address never opened")
            },
            ConformanceCase("aLinkOpensTheAddressItsStateHolds", proves: [
                VerdictSubject(ButtonContract.address),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let address = State(wrappedValue: "https://www.swift.org")
                s.start {
                    VStack {
                        Link("Swift", address: address.projectedValue).id("link")
                        Button("Blog") { address.wrappedValue = "https://www.swift.org/blog" }.id("change")
                    }
                }

                try s.perform(.activate, on: s.element("change"))
                s.turn()
                try s.perform(.activate, on: s.element("link"))
                try s.settle { try s.launched() == ["https://www.swift.org/blog"] }
                s.expect(try s.launched(), ["https://www.swift.org/blog"], "the address the state holds now")
            },
            ConformanceCase("aLinksWordsAndAddressEachFollowTheirState", proves: [
                VerdictSubject(TextElementContract.text, on: ButtonContract.self), VerdictSubject(ButtonContract.address),
            ], needs: [
                VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
                VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
            ]) { s in
                let words = State(wrappedValue: "Swift")
                let address = State(wrappedValue: "https://www.swift.org")
                s.start {
                    VStack {
                        Link(words.projectedValue, address: address.projectedValue).id("link")
                        Button("Words") { words.wrappedValue = "Swift's blog" }.id("words")
                        Button("Address") { address.wrappedValue = "https://www.swift.org/blog" }.id("address")
                    }
                }
                let link = try s.element("link")
                s.expect(try s.held(TextElementContract.text, on: link), "Swift")

                try s.perform(.activate, on: s.element("words"))
                try s.settle { try s.held(TextElementContract.text, on: link) == "Swift's blog" }
                s.expect(try s.held(TextElementContract.text, on: link), "Swift's blog", "the words the state holds now")
                try s.perform(.activate, on: link)
                try s.settle { try s.launched() == ["https://www.swift.org"] }
                s.expect(try s.launched(), ["https://www.swift.org"], "the address kept as the words changed")

                try s.perform(.activate, on: s.element("address"))
                s.turn()
                s.expect(try s.held(TextElementContract.text, on: link), "Swift's blog", "the words kept as the address changed")
                try s.perform(.activate, on: link)
                try s.settle { try s.launched() == ["https://www.swift.org", "https://www.swift.org/blog"] }
                s.expect(try s.launched(), ["https://www.swift.org", "https://www.swift.org/blog"], "the address the state holds now")
            },
            ConformanceCase("aRolesKeyPressesTheButtonUnlessItStatesOne", proves: [
                VerdictSubject(ButtonContract.role), VerdictSubject(ShortcutElementContract.keyboardShortcut, on: ButtonContract.self),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let heard = Received<String>()
                s.start {
                    VStack {
                        Button("Cancel") { heard.values.append("cancel") }.role(.cancel).id("cancel")
                        Button("Save") { heard.values.append("save") }.role(.primary).id("save")
                        Button("Send") { heard.values.append("send") }.role(.primary).keyboardShortcut("e")
                            .id("send")
                    }
                }

                try s.perform(.pressKeys(KeyboardShortcut(.return, modifiers: [])), on: s.element("save"))
                s.settle { heard.values == ["save"] }
                s.expect(heard.values, ["save"], "Return presses the main action")

                try s.perform(.pressKeys(KeyboardShortcut(.escape, modifiers: [])), on: s.element("cancel"))
                s.settle { heard.values == ["save", "cancel"] }
                s.expect(heard.values, ["save", "cancel"], "Escape presses the way out")

                try s.perform(.pressKeys(KeyboardShortcut("e")), on: s.element("send"))
                s.settle { heard.values == ["save", "cancel", "send"] }
                s.expect(heard.values, ["save", "cancel", "send"], "a shortcut stated takes the place of the role's key")
            },
            ConformanceCase("anOrdinaryButtonIsPressedByNoKey", proves: [
                VerdictSubject(ButtonContract.role),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let main = State(wrappedValue: true)
                let heard = Received<String>()
                s.start {
                    VStack {
                        Button("Save") { heard.values.append("save") }.role(main.wrappedValue ? .primary : .normal)
                            .id("save")
                        Button("Plain") { main.wrappedValue = false }.id("plain")
                    }
                }

                try s.perform(.pressKeys(KeyboardShortcut(.return, modifiers: [])), on: s.element("save"))
                s.settle { heard.values == ["save"] }
                s.expect(heard.values, ["save"], "Return presses the main action")

                try s.perform(.activate, on: s.element("plain"))
                s.settle { !main.wrappedValue }
                s.turn()
                try s.perform(.pressKeys(KeyboardShortcut(.return, modifiers: [])), on: s.element("save"))
                s.turn()
                s.expect(heard.values, ["save"], "an ordinary action, Return presses it no more")
            },
            ConformanceCase("returnIsTheFieldsWhileItIsTypedInto", proves: [
                VerdictSubject(ButtonContract.role),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self), VerdictSubject(FocusElementContract.focus, on: "TextField")]) { s in
                let heard = Received<String>()
                s.start {
                    VStack {
                        TextField("").id("field")
                        Button("Save") { heard.values.append("save") }.role(.primary).id("save")
                    }
                }
                let field = try s.element("field")

                try s.perform(.focus, on: field)
                try s.settle { try s.focused(field) }
                try s.perform(.pressKeys(KeyboardShortcut(.return, modifiers: [])), on: s.element("save"))
                s.turn()
                s.expect(heard.values, [], "Return ends what was typed, the button stays as it was")
            },
            ConformanceCase("aStyleThatLeavesTakesItsLookWithIt", proves: [
                VerdictSubject(ButtonContract.self),
            ], needs: [VerdictSubject(StyledElementContract.style, on: "Button")]) { s in
                let platform = State(wrappedValue: false)
                s.start { LeavingStyle(platform: platform.projectedValue) }
                let (styled, bare) = (try s.element("styled"), try s.element("bare"))
                try s.settle { try s.shows(.red, on: styled, at: Point(x: 4, y: 8)) }

                platform.wrappedValue = true
                let sizes = { () throws -> [Double] in
                    let (one, other) = (try s.place(of: styled), try s.place(of: bare))
                    return [one.width - other.width, one.height - other.height]
                }
                try s.settle {
                    try !s.shows(.red, on: styled, at: Point(x: 4, y: 8)) && sizes().allSatisfy { abs($0) < 0.5 }
                }
                s.expect(try s.shows(.red, on: styled, at: Point(x: 4, y: 8)), false, "the style's fill gone")
                let apart = try sizes()
                s.expect(apart[0], 0, within: 0.5, "as wide as one that never wore it")
                s.expect(apart[1], 0, within: 0.5, "as tall")
            },
        ]
    }
}

/// A button wearing the sheet's style - a red fill and wide room - until `platform` says its platform's own look,
/// beside one that never wore the style.
private struct LeavingStyle: View {
    @Binding var platform: Bool
    @Environment(\.application) private var application

    var body: some View {
        let application = self.application
        return VStack {
            Button("Save").style(platform ? .platform : nil).id("styled")
            Button("Save").style(.platform).id("bare")
        }
        .horizontalAlignment(.start)
        .verticalAlignment(.start)
        .onCreated {
            application.styles = StyleSheet {
                Style<Button>().background(.red).padding(horizontal: 30, vertical: 20)
            }
        }
    }
}
