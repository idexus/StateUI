// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A link whose content a state takes away and gives back, its words a state of their own.
private struct LinkRow: View {
    let holds: State<Bool>
    let words: State<String>
    var heard = Received<String>()

    var body: some View {
        VStack {
            if holds.wrappedValue {
                Link(words.projectedValue, address: "https://example.com/docs") {
                    VStack {
                        Text("Documentation").id("words")
                        Text("example.com")
                    }
                    .id("content")
                }
                .id("row")
                .onClicked { heard.values.append("opened") }
            } else {
                Link(words.projectedValue, address: "https://example.com/docs").id("row")
                    .onClicked { heard.values.append("opened") }
            }
        }
        .alignment(horizontal: .start)
    }
}

/// A link's content: the link is named by its words with its content out of a reader's way, keeps its content as
/// its words change, shows its words again once the content goes; its content stands in it, and it opens once as
/// the user chooses it.
/// Design: docs/design/views/controls.md#a-controls-own-content
enum LinkContentCases {
    private static let shows = VerdictSubject(ControlContentElementContract.showsContent, on: ButtonContract.self)
    private static let stands = VerdictSubject(ControlContentContract.self)
    private static let opens = VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)
    private static let name = VerdictSubject(VisualElementContract.accessibilityLabel, on: ButtonContract.self)
    private static let address = VerdictSubject(ButtonContract.address)

    /// The cases proving the link stands its content: its name, its words changing under it, its words once it goes.
    @MainActor
    static var showing: [ConformanceCase] { [named, wordsChange, gone, hovered] }

    /// A part of the content wears its look while the pointer stands over its link, as the host reports it.
    @MainActor
    static var hovered: ConformanceCase {
        ConformanceCase("Link.aPartFollowsThePointerOverItsLink", proves: [shows], needs: [
            VerdictSubject(VisualElementContract.opacity, on: TextContract.self),
        ]) { s in
            s.start {
                VStack {
                    Link("Documentation", address: "https://example.com") {
                        Text("Documentation").id("part").controlState(.hovered, of: Link.self) { $0.opacity(0.7) }
                    }
                    .id("row")
                }
                .alignment(horizontal: .start)
            }
            let (row, part) = (try s.element("row"), try s.element("part"))
            try s.settle { try s.place(of: part).width > 0 }
            try s.perform(.hover(at: Point(x: 4, y: 4)), on: row)
            // The look moves there as its animation does: read once it stands.
            try s.settle { abs((try s.held(VisualElementContract.opacity, on: part) ?? 1) - 0.7) < 0.01 }
            s.expect(try s.held(VisualElementContract.opacity, on: part), 0.7, within: 0.01, "the part with the pointer over its link")
        }
    }

    /// The cases proving the content stands in the link, which opens once as the user chooses it.
    @MainActor
    static var standing: [ConformanceCase] { [opensWithIt] }

    /// The link's words name it, its content out of a screen reader's way with all it holds.
    @MainActor
    static var named: ConformanceCase {
        ConformanceCase("Link.itsWordsNameItWithItsContentOutOfAReadersWay", proves: [shows], needs: [
            name, VerdictSubject(VisualElementContract.accessibilityPresence, on: StackContract.self),
        ]) { s in
            s.start { LinkRow(holds: State(wrappedValue: true), words: State(wrappedValue: "Documentation")) }
            let (row, content) = (try s.element("row"), try s.element("content"))
            try s.settle { try s.place(of: content).width > 0 }
            try s.settle { try s.held(VisualElementContract.accessibilityLabel, on: row) == "Documentation" }
            s.expect(try s.held(VisualElementContract.accessibilityLabel, on: row), "Documentation", "its words name it")
            s.expect(try s.held(VisualElementContract.accessibilityPresence, on: content), .hiddenWithContents,
                     "its content out of a reader's way with all it holds")
        }
    }

    /// A mounted link's words changed name it anew and leave its content standing - the words are never written over
    /// the content.
    @MainActor
    static var wordsChange: ConformanceCase {
        ConformanceCase("Link.itsWordsChangedKeepItsContent", proves: [shows], needs: [name]) { s in
            let words = State(wrappedValue: "Documentation")
            s.start { LinkRow(holds: State(wrappedValue: true), words: words) }
            try s.settle { try s.place(of: s.element("words")).width > 0 }

            words.wrappedValue = "Guides"
            try s.settle { try s.held(VisualElementContract.accessibilityLabel, on: s.element("row")) == "Guides" }
            s.expect(try s.held(VisualElementContract.accessibilityLabel, on: s.element("row")), "Guides", "named anew")
            s.expect(try s.place(of: s.element("words")).width > 0, true, "its content standing still")
        }
    }

    /// Content gone, the link shows its words and opens still; given back, its content stands again.
    @MainActor
    static var gone: ConformanceCase {
        ConformanceCase("Link.contentGoneTheLinkShowsItsWords", proves: [shows], needs: [
            opens, address, VerdictSubject(TextElementContract.text, on: ButtonContract.self),
        ]) { s in
            let (holds, heard) = (State(wrappedValue: true), Received<String>())
            s.start { LinkRow(holds: holds, words: State(wrappedValue: "Documentation"), heard: heard) }
            try s.settle { try s.place(of: s.element("words")).width > 0 }

            holds.wrappedValue = false
            try s.settle { try !s.isShown("words") }
            try s.settle { try s.held(TextElementContract.text, on: s.element("row")) == "Documentation" }
            s.expect(try s.held(TextElementContract.text, on: s.element("row")), "Documentation", "its words again")
            try s.settle { try s.place(of: s.element("row")).width > 0 }
            try s.perform(.activate, on: s.element("row"))
            try s.settle { try s.launched() == ["https://example.com/docs"] && heard.values == ["opened"] }
            s.turn()
            s.expect(try s.launched(), ["https://example.com/docs"], "and it opens its address still, once")
            s.expect(heard.values, ["opened"], "its click heard once")

            holds.wrappedValue = true
            try s.settle { try s.isShown("words") }
            s.expect(try s.place(of: s.element("words")).width > 0, true, "content given back stands again")
        }
    }

    /// The content's parts stand inside the link, and the link opens once as the user chooses it, its content standing.
    @MainActor
    static var opensWithIt: ConformanceCase {
        ConformanceCase("Link.aLinksContentStandsInItAsItOpens", proves: [stands], needs: [opens, address]) { s in
            let heard = Received<String>()
            s.start { LinkRow(holds: State(wrappedValue: true), words: State(wrappedValue: "Documentation"), heard: heard) }
            let (row, words) = (try s.element("row"), try s.element("words"))
            try s.settle { try s.place(of: words).width > 0 }
            let (outer, inner) = (try s.place(of: row), try s.place(of: words))
            s.expect(
                inner.x >= outer.x - 1 && inner.y >= outer.y - 1 && inner.x + inner.width <= outer.x + outer.width + 1
                    && inner.y + inner.height <= outer.y + outer.height + 1,
                true, "its words inside the link: \(inner) in \(outer)")

            try s.perform(.activate, on: row)
            try s.settle { try !s.launched().isEmpty && !heard.values.isEmpty }
            s.turn()
            s.expect(try s.launched(), ["https://example.com/docs"], "its address opened once")
            s.expect(heard.values, ["opened"], "its click heard once")
            s.expect(try s.place(of: s.element("words")).width > 0, true, "its content standing as it opens")
        }
    }
}
