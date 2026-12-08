// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `LinkContract` on a host: a link the user chooses opens its address as a launched one opens, and its handler runs
/// once - the address a state holds too, as it stands when chosen; a disabled one does neither.
@_spi(Host) public enum LinkFamily: ConformanceFamily {
    public static let name = "Link"

    public static var cases: [ConformanceCase] { written.proving(LinkContract.self) }

    /// Every case written for the element: its own members, and its tiers' a tier's family takes up.
    @MainActor static var written: [ConformanceCase] {
        [
            MemberCases.standsAlone("Link"),
            ConformanceCase("aChosenLinkOpensItsAddress", proves: [
                VerdictSubject(LinkContract.address),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: LinkContract.self)]) { s in
                s.start { VStack { Link("Swift", address: "https://www.swift.org/about").id("link") } }

                try s.perform(.activate, on: s.element("link"))
                try s.settle { try s.launched() == ["https://www.swift.org/about"] }
                s.expect(try s.launched(), ["https://www.swift.org/about"], "its address opened")
            },
            // In a menu a link is the menu's command: chosen, it opens its address, then its handler hears it.
            ConformanceCase("aLinkInAMenuOpensItsAddress", proves: [
                VerdictSubject(LinkContract.address),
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
            ConformanceCase("aDisabledLinkOpensNothing", proves: [
                VerdictSubject(ClickElementContract.clicked, on: LinkContract.self), VerdictSubject(LinkContract.address),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: LinkContract.self)]) { s in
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
                VerdictSubject(LinkContract.address),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: LinkContract.self), VerdictSubject(ClickElementContract.clicked, on: LinkContract.self)]) { s in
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
                VerdictSubject(TextElementContract.text, on: LinkContract.self), VerdictSubject(LinkContract.address),
            ], needs: [
                VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
                VerdictSubject(ClickElementContract.clicked, on: LinkContract.self),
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
        ]
    }
}
