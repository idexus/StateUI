// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A row whose content a state takes away and gives back.
private struct ContentRow: View {
    let holds: State<Bool>
    let heard: Received<String>

    var body: some View {
        VStack {
            if holds.wrappedValue {
                Button("Account") { heard.values.append("opened") }.id("row").content { Text("My account").id("words") }
            } else {
                Button("Account") { heard.values.append("opened") }.id("row")
            }
        }
        .horizontalAlignment(.start)
    }
}

/// `ControlContentElementContract` on a host: a control showing content shows it as the tree says - a part of it
/// following the control's press, with the content standing - is named by its words with its content out of a
/// screen reader's way, and shows its words again once the content goes, its action its own both ways.
@_spi(Host) public enum ControlContentElementFamily: ConformanceFamily {
    public static let name = "ControlContentElement"

    private static let shows = VerdictSubject(ControlContentElementContract.showsContent, on: ButtonContract.self)

    public static var cases: [ConformanceCase] {
        [
            ConformanceCase("Button.aPartFollowsItsControlsPress", proves: [shows], needs: [
                VerdictSubject(PressElementContract.pressed, on: ButtonContract.self),
                VerdictSubject(PressElementContract.released, on: ButtonContract.self),
                VerdictSubject(VisualElementContract.opacity, on: TextContract.self),
            ]) { s in
                s.start {
                    VStack {
                        Button("Account") {}.id("row").content {
                            VStack {
                                Text("My account").id("words")
                                Text(">").id("part").controlState(.pressed, of: Button.self) { $0.opacity(0.5) }
                            }
                        }
                    }
                    .horizontalAlignment(.start)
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
            },
            ConformanceCase("Button.itsWordsNameItWithItsContentOutOfAReadersWay", proves: [shows], needs: [
                VerdictSubject(VisualElementContract.accessibilityLabel, on: ButtonContract.self),
                VerdictSubject(VisualElementContract.accessibilityPresence, on: StackContract.self),
            ]) { s in
                s.start {
                    VStack {
                        Button("Account") {}.id("row").content {
                            VStack {
                                Text("My account")
                                Text("Manage your profile")
                            }
                            .id("content")
                        }
                    }
                    .horizontalAlignment(.start)
                }
                let (row, content) = (try s.element("row"), try s.element("content"))
                try s.settle { try s.place(of: content).width > 0 }
                try s.settle { try s.held(VisualElementContract.accessibilityLabel, on: row) == "Account" }
                s.expect(try s.held(VisualElementContract.accessibilityLabel, on: row), "Account", "its words name it")
                s.expect(try s.held(VisualElementContract.accessibilityPresence, on: content), .hiddenWithContents,
                         "its content out of a reader's way with all it holds")
            },
            ConformanceCase("Button.contentGoneTheControlShowsItsWords", proves: [shows], needs: [
                VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
                VerdictSubject(TextElementContract.text, on: ButtonContract.self),
            ]) { s in
                let holds = State(wrappedValue: true)
                let heard = Received<String>()
                s.start { ContentRow(holds: holds, heard: heard) }
                try s.settle { try s.place(of: s.element("words")).width > 0 }
                try s.perform(.activate, on: s.element("row"))
                s.settle { heard.values == ["opened"] }
                s.expect(heard.values, ["opened"], "its action with content")

                holds.wrappedValue = false
                try s.settle { try !s.isShown("words") }
                try s.settle { try s.held(TextElementContract.text, on: s.element("row")) == "Account" }
                s.expect(try s.held(TextElementContract.text, on: s.element("row")), "Account", "its words again")
                try s.perform(.activate, on: s.element("row"))
                s.settle { heard.values == ["opened", "opened"] }
                s.expect(heard.values, ["opened", "opened"], "and its action still")

                holds.wrappedValue = true
                try s.settle { try s.isShown("words") }
                s.expect(try s.place(of: s.element("words")).width > 0, true, "content given back stands again")
            },
        ]
    }
}
