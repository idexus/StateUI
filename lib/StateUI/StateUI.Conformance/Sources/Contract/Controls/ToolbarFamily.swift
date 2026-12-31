// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A page holding a toolbar between its words, a stated spacing apart: a state takes its items away, another hides
/// it, and the page says which it holds.
private struct EditorPage: View {
    let holds: State<Bool>
    var shown = State(wrappedValue: true)
    var enabled = State(wrappedValue: true)
    let heard: Received<String>

    var body: some View {
        NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
            VStack {
                Text("Above").id("above")
                Toolbar {
                    if holds.wrappedValue {
                        Button("Bold") { heard.values.append("bold") }.id("bold").placement(at: .start)
                        Button("Share") { heard.values.append("share") }.id("share")
                        Button("Clear") { heard.values.append("clear") }.id("clear").placement(at: .overflow)
                    }
                }
                .id("toolbar")
                .isVisible(shown.projectedValue)
                .isEnabled(enabled.wrappedValue)
                Text("Below").id("below")
                Text(holds.wrappedValue ? "holding" : "empty").id("said")
                Button("Turn") { holds.wrappedValue.toggle() }.id("turn")
                Button("Hide") { shown.wrappedValue.toggle() }.id("hide")
                Button("Able") { enabled.wrappedValue.toggle() }.id("able")
            }
            .spacing(12)
            .pageTitle("Editor")
        } destination: { _ in Text("Pushed") }
    }
}

/// A page holding a toolbar on a background of its view's own, given a bar's ground on demand - one toolbar by its
/// id, whichever it wears.
private struct GroundPage: View {
    let painted: State<Bool>

    var body: some View {
        VStack {
            if painted.wrappedValue {
                Toolbar { Button("Bold") {} }.id("toolbar")
                    .background(Material.color(.firebrick)).barBackground(.color(.steelBlue))
            } else {
                Toolbar { Button("Bold") {} }.id("toolbar").background(Material.color(.firebrick))
            }
            Button("Paint") { painted.wrappedValue.toggle() }.id("paint")
        }
    }
}

/// `ToolbarContract` on a host: a toolbar stands in its page's content where its layout puts it, as wide as its room;
/// it shows its items by a bar's rules - at its start, at its end, behind its overflow - and an item chosen runs;
/// its page shows none of them on its own bars; holding nothing it stands not shown, with no room and no spacing of
/// its own; hidden by its owner it stays hidden whatever it holds; disabled, it holds its items out of reach; its
/// bar's ground stands while it is given one, and its view's own background where it is not.
@_spi(Host) public enum ToolbarFamily: ConformanceFamily {
    public static let name = "Toolbar"

    private static let proves = [VerdictSubject(ToolbarContract.self)]

    public static var cases: [ConformanceCase] {
        [
            MemberCases.standsAlone("Toolbar"),
            ConformanceCase("itStandsWhereItsLayoutPutsIt", proves: proves) { s in
                s.start { EditorPage(holds: State(wrappedValue: true), heard: Received<String>()) }
                let (above, bar, below) = (try s.element("above"), try s.element("toolbar"), try s.element("below"))
                try s.settle { try s.place(of: bar).height > 0 && s.place(of: below).height > 0 }
                let (over, place, under) = (try s.place(of: above), try s.place(of: bar), try s.place(of: below))
                s.expect(place.y >= over.y + over.height - 1 && under.y >= place.y + place.height - 1, true,
                         "between the words above it and below: \(over), \(place), \(under)")
                s.expect(place.width >= max(over.width, under.width), true, "as wide as its room: \(place)")
            },
            ConformanceCase("itShowsItsItemsByABarsRules", proves: proves, needs: [
                VerdictSubject(ClickElementContract.clicked, on: ToolbarButtonContract.self),
            ]) { s in
                let heard = Received<String>()
                s.start { EditorPage(holds: State(wrappedValue: true), heard: heard) }
                let bar = try s.element("toolbar")
                // Which side a group stands at is a host's look: its items on the bar, then those behind its overflow.
                try s.settle { try reading(s.toolbar(bar)) == "[bold] [share]|clear" }
                s.expect(try reading(s.toolbar(bar)), "[bold] [share]|clear", "its items on it, one behind its overflow")

                try s.perform(.activate, on: s.element("bold"))
                s.settle { heard.values == ["bold"] }
                s.expect(heard.values, ["bold"], "an item chosen runs")
                try s.perform(.activate, on: s.element("clear"))
                s.settle { heard.values == ["bold", "clear"] }
                s.expect(heard.values, ["bold", "clear"], "and one behind its overflow")
            },
            ConformanceCase("itsPageShowsNoneOfItOnItsOwnBars", proves: proves) { s in
                s.start { EditorPage(holds: State(wrappedValue: true), heard: Received<String>()) }
                let bar = try s.element("toolbar")
                try s.settle { try reading(s.toolbar(bar)) == "[bold] [share]|clear" }
                let page = try shownPage(s)
                s.expect(try reading(s.bar(of: page, at: .top)), "|", "none on the page's bar")
                s.expect(try reading(s.bar(of: page, at: .bottom)), "|", "none at the page's foot")
            },
            ConformanceCase("holdingNothingItTakesNoRoom", proves: proves, needs: [
                VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
                VerdictSubject(VisualElementContract.isVisible, on: "Toolbar"),
            ]) { s in
                let holds = State(wrappedValue: true)
                s.start { EditorPage(holds: holds, heard: Received<String>()) }
                let (above, bar, below) = (try s.element("above"), try s.element("toolbar"), try s.element("below"))
                let gap = { try s.place(of: below).y - (s.place(of: above).y + s.place(of: above).height) }
                try s.settle { try s.place(of: bar).height > 0 && gap() > s.place(of: bar).height }
                let over = try s.place(of: above)
                let spacing = try s.place(of: bar).y - (over.y + over.height)
                let standing = try gap()
                s.expect(spacing > 0, true, "the stack's spacing above it: \(spacing)")

                // Holding nothing it stands not shown, as a view hidden: what stood beside it travels to its new
                // place - the case waits for it - one spacing from the words above, with none of the toolbar's own.
                try s.perform(.activate, on: s.element("turn"))
                try s.settle { try s.held(VisualElementContract.isVisible, on: bar) == false }
                s.expect(try s.held(VisualElementContract.isVisible, on: bar), false, "holding nothing, not shown")
                try s.settle { try abs(gap() - spacing) <= 1 }
                s.expect(try gap(), spacing, within: 1, "no room and no spacing of its own")
                s.expect(try reading(s.toolbar(bar)), "|", "and shows nothing")

                try s.perform(.activate, on: s.element("turn"))
                try s.settle { try s.held(VisualElementContract.isVisible, on: bar) == true }
                try s.settle { try reading(s.toolbar(bar)) == "[bold] [share]|clear" && abs(gap() - standing) <= 1 }
                s.expect(try reading(s.toolbar(bar)), "[bold] [share]|clear", "its items given back stand again")
                s.expect(try gap(), standing, within: 1, "in the room it stood in")
            },
            ConformanceCase("madeHoldingNothingItStandsNotShown", proves: proves, needs: [
                VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
                VerdictSubject(VisualElementContract.isVisible, on: "Toolbar"),
            ]) { s in
                // A toolbar whose items stand behind a condition that is false as it is made: no group names it.
                let holds = State(wrappedValue: false)
                s.start { EditorPage(holds: holds, heard: Received<String>()) }
                let (above, bar, below) = (try s.element("above"), try s.element("toolbar"), try s.element("below"))
                let gap = { try s.place(of: below).y - (s.place(of: above).y + s.place(of: above).height) }
                try s.settle {
                    try s.place(of: below).height > 0 && s.held(VisualElementContract.isVisible, on: bar) == false
                }
                s.expect(try s.held(VisualElementContract.isVisible, on: bar), false, "made holding nothing, not shown")
                s.expect(try reading(s.toolbar(bar)), "|", "and shows nothing")
                let empty = try gap()

                try s.perform(.activate, on: s.element("turn"))
                try s.settle { try s.held(VisualElementContract.isVisible, on: bar) == true }
                try s.settle { try reading(s.toolbar(bar)) == "[bold] [share]|clear" && s.place(of: bar).height > 0 }
                s.expect(try reading(s.toolbar(bar)), "[bold] [share]|clear", "its items given stand on it")
                let over = try s.place(of: above)
                let spacing = try s.place(of: bar).y - (over.y + over.height)
                s.expect(spacing > 0, true, "the stack's spacing above it: \(spacing)")
                s.expect(empty, spacing, within: 1, "made empty, it took no room and no spacing of its own")
            },
            ConformanceCase("hiddenItStaysHiddenAsItsItemsChange", proves: proves, needs: [
                VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
                VerdictSubject(VisualElementContract.isVisible, on: "Toolbar"),
                VerdictSubject(TextElementContract.text, on: TextContract.self),
            ]) { s in
                let (holds, shown) = (State(wrappedValue: true), State(wrappedValue: true))
                s.start { EditorPage(holds: holds, shown: shown, heard: Received<String>()) }
                let (bar, said) = (try s.element("toolbar"), try s.element("said"))
                try s.settle { try reading(s.toolbar(bar)) == "[bold] [share]|clear" }

                try s.perform(.activate, on: s.element("hide"))
                try s.settle { try s.held(VisualElementContract.isVisible, on: bar) == false }
                s.expect(try s.held(VisualElementContract.isVisible, on: bar), false, "hidden as its owner says")

                // Its items taken away and given back while it is hidden: holding something is no say that it shows.
                for words in ["empty", "holding"] {
                    try s.perform(.activate, on: s.element("turn"))
                    try s.settle { try s.held(TextElementContract.text, on: said) == words }
                    s.turn()
                    s.expect(try s.held(VisualElementContract.isVisible, on: bar), false, "\(words), hidden still")
                }

                try s.perform(.activate, on: s.element("hide"))
                try s.settle { try s.held(VisualElementContract.isVisible, on: bar) == true }
                try s.settle { try reading(s.toolbar(bar)) == "[bold] [share]|clear" }
                s.expect(try reading(s.toolbar(bar)), "[bold] [share]|clear", "shown again, with what it holds now")
            },
            ConformanceCase("disabledItHoldsItsItemsOutOfReach", proves: proves, needs: [
                VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
                VerdictSubject(ClickElementContract.clicked, on: ToolbarButtonContract.self),
            ]) { s in
                let (holds, enabled, heard) = (State(wrappedValue: true), State(wrappedValue: false), Received<String>())
                s.start { EditorPage(holds: holds, enabled: enabled, heard: heard) }
                let bar = try s.element("toolbar")
                try s.settle { try reading(s.toolbar(bar)) == "[!bold] [!share]|!clear" }
                s.expect(try reading(s.toolbar(bar)), "[!bold] [!share]|!clear", "disabled, none can be chosen")
                try s.perform(.activate, on: s.element("bold"))
                s.turn()
                s.expect(heard.values, [], "out of reach, it ran nothing")

                try s.perform(.activate, on: s.element("able"))
                try s.settle { try reading(s.toolbar(bar)) == "[bold] [share]|clear" }
                s.expect(try reading(s.toolbar(bar)), "[bold] [share]|clear", "enabled, its items with it")
                try s.perform(.activate, on: s.element("bold"))
                s.settle { heard.values == ["bold"] }
                s.expect(heard.values, ["bold"], "in reach, an item runs")
            },
            ConformanceCase("itsBarsGroundStandsAndItsViewsBackgroundWithoutIt", proves: proves, needs: [
                VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
                VerdictSubject(BarElementContract.barBackground, on: "Toolbar"),
                VerdictSubject(BackgroundElementContract.background, on: "Toolbar"),
            ]) { s in
                let painted = State(wrappedValue: false)
                s.start { GroundPage(painted: painted) }
                let bar = try s.element("toolbar")
                try s.settle { try s.held(BackgroundElementContract.background, on: bar) == .color(.firebrick) }
                s.expect(try s.held(BackgroundElementContract.background, on: bar), .color(.firebrick),
                         "its view's own background")

                try s.perform(.activate, on: s.element("paint"))
                try s.settle { try s.held(BarElementContract.barBackground, on: bar) == .color(.steelBlue) }
                s.expect(try s.held(BarElementContract.barBackground, on: bar), .color(.steelBlue),
                         "the bar's ground, written after the background")

                try s.perform(.activate, on: s.element("paint"))
                try s.settle { try s.held(BackgroundElementContract.background, on: bar) == .color(.firebrick) }
                s.expect(try s.held(BackgroundElementContract.background, on: bar), .color(.firebrick),
                         "its view's background again, the bar's ground gone")
                s.expect(try s.element("toolbar") === bar, true, "one toolbar throughout")
            },
        ]
    }
}
