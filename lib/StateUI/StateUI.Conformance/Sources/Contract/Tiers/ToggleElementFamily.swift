// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `ToggleElementContract` on a host: the user's turn is heard once and lands on the state; the program's is shown
/// and heard by nobody - on each element wearing the tier, in the place it stands.
@_spi(Host) public enum ToggleElementFamily: ConformanceFamily {
    public static let name = "ToggleElement"

    public static var cases: [ConformanceCase] {
        Specimens.forms[ToggleContract.name, default: []].flatMap { specimen in
            flips(specimen)
        } + [
            aButtonsLabelFollowsItsTurn,
            ConformanceCase("MenuToggle.itsWordsFollowTheStateItsLabelReads", proves: [
                VerdictSubject(TextElementContract.text, on: MenuToggleContract.self),
            ], needs: [VerdictSubject(ToggleElementContract.toggled, on: MenuToggleContract.self)]) { s in
                try labelFollows(TextElementContract.text, ["Play", "Stop"], in: s) { label, on in
                    AnyView(Text("Row").contextMenu { Toggle(isOn: on, label: label).id("player") }.id("row"))
                }
            },
            ConformanceCase("MenuToggle.itsPictureFollowsTheStateItsLabelReads", proves: [
                VerdictSubject(IconElementContract.icon, on: MenuToggleContract.self),
            ], needs: [VerdictSubject(ToggleElementContract.toggled, on: MenuToggleContract.self)]) { s in
                try labelFollows(IconElementContract.icon, ["test_dot.png", "test_wide.png"], in: s) { label, on in
                    AnyView(Text("Row").contextMenu { Toggle(isOn: on, label: label).id("player") }.id("row"))
                }
            },
            ConformanceCase("ToolbarToggle.itsPictureFollowsTheStateItsLabelReads", proves: [
                VerdictSubject(IconElementContract.icon, on: ToolbarToggleContract.self),
            ], needs: [VerdictSubject(ToggleElementContract.toggled, on: ToolbarToggleContract.self)]) { s in
                try labelFollows(IconElementContract.icon, ["test_dot.png", "test_wide.png"], in: s) { label, on in
                    AnyView(NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        Text("Page").pageTitle("Page").toolbar { Toggle(isOn: on, label: label).id("player") }
                    } destination: { _ in Text("Pushed") })
                }
            },
            ConformanceCase("MenuToggle.anEntryChosenTurnsItsStateOver", proves: [
                VerdictSubject(ToggleElementContract.toggled, on: MenuToggleContract.self),
                VerdictSubject(ToggleElementContract.isOn, on: MenuToggleContract.self),
            ]) { s in
                let on = State(wrappedValue: false)
                let heard = Received<Bool>()
                s.start {
                    Text("Row").contextMenu {
                        MenuToggle("Ruler", isOn: on.projectedValue).onToggled { heard.values.append($0) }.id("ruler")
                    }.id("row")
                }

                try s.perform(.activate, on: s.element("ruler"))
                s.settle { on.wrappedValue }
                s.expect(on.wrappedValue, true, "chosen unchecked, the state turns on")
                try s.settle { try s.held(ToggleElementContract.isOn, on: s.element("ruler")) == true }
                s.expect(try s.held(ToggleElementContract.isOn, on: s.element("ruler")), true, "and the entry stands checked")

                try s.perform(.activate, on: s.element("ruler"))
                s.settle { !on.wrappedValue }
                s.expect(on.wrappedValue, false, "chosen checked, the state turns off")
                s.expect(heard.values, [true, false], "each turn heard with the way it turned")
            },
            ConformanceCase("ToolbarToggle.anItemChosenTurnsItsStateOver", proves: [
                VerdictSubject(ToggleElementContract.toggled, on: ToolbarToggleContract.self),
                VerdictSubject(ToggleElementContract.isOn, on: ToolbarToggleContract.self),
            ]) { s in
                let ruler = State(wrappedValue: false)
                let grid = State(wrappedValue: false)
                let heard = Received<Bool>()
                s.start {
                    ToolbarToggleFamily.page {
                        [
                            ToolbarToggle("Ruler", isOn: ruler.projectedValue).onToggled { heard.values.append($0) }
                                .id("ruler"),
                            ToolbarToggle("Grid", isOn: grid.projectedValue).placement(at: .overflow).id("grid"),
                        ]
                    }
                }

                try s.perform(.activate, on: s.element("ruler"))
                s.settle { ruler.wrappedValue }
                s.expect(ruler.wrappedValue, true, "chosen off, the state turns on")
                try s.settle { try s.held(ToggleElementContract.isOn, on: s.element("ruler")) == true }
                s.expect(try s.held(ToggleElementContract.isOn, on: s.element("ruler")), true, "and the item stands on")

                try s.perform(.activate, on: s.element("ruler"))
                s.settle { !ruler.wrappedValue }
                s.expect(ruler.wrappedValue, false, "chosen on, the state turns off")
                s.expect(heard.values, [true, false], "each turn heard with the way it turned")

                try s.perform(.activate, on: s.element("grid"))
                s.settle { grid.wrappedValue }
                s.expect(grid.wrappedValue, true, "one in the overflow turns alike")
            },
            ConformanceCase("ToolbarToggle.aTurnTheProgramTakesBackLeavesTheItemAsTheTreeSays", proves: [
                VerdictSubject(ToggleElementContract.isOn, on: ToolbarToggleContract.self),
            ], needs: [VerdictSubject(ToggleElementContract.toggled, on: ToolbarToggleContract.self)]) { s in
                let pinned = State(wrappedValue: false)
                let locked = State(wrappedValue: true)
                let heard = Received<Bool>()
                s.start {
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        Text("Draft")
                            .pageTitle("Draft")
                            .toolbar {
                                Toggle("Pin", isOn: pinned.projectedValue)
                                    .onToggled { heard.values.append($0); pinned.wrappedValue = false }
                                    .id("pin")
                            }
                            .toolbar(.bottom) {
                                Toggle("Lock", isOn: locked.projectedValue)
                                    .onToggled { heard.values.append($0); locked.wrappedValue = true }
                                    .id("lock")
                            }
                    } destination: { _ in Text("Pushed") }
                }
                try s.settle { try s.held(ToggleElementContract.isOn, on: s.element("lock")) == true }

                try s.perform(.activate, on: s.element("pin"))
                s.settle { heard.values.count == 1 }
                s.turn()
                s.expect(heard.values, [true])
                s.expect(try s.held(ToggleElementContract.isOn, on: s.element("pin")), false, "off, as the state it was turned back to")

                try s.perform(.activate, on: s.element("lock"))
                s.settle { heard.values.count == 2 }
                s.turn()
                s.expect(heard.values, [true, false])
                s.expect(try s.held(ToggleElementContract.isOn, on: s.element("lock")), true, "on, at the foot as on the bar")
            },
        ]
    }

    /// A setting whose label reads its state - "Play" with one picture while off, "Stop" with another while on - placed by
    /// `page`: `member` is held as the label says it in either state, turned by the user and back.
    @MainActor private static func labelFollows<Owner, Value: HostRepresentable & Equatable>(
        _ member: ElementProperty<Owner, Value>, _ values: [Value], in s: CaseHarness,
        _ page: @escaping @MainActor (_ label: () -> Label, _ on: Binding<Bool>) -> AnyView
    ) throws {
        let on = State(wrappedValue: false)
        s.start {
            page({ on.wrappedValue ? Label("Stop", icon: "test_wide.png") : Label("Play", icon: "test_dot.png") }, on.projectedValue)
        }
        for (turn, value) in [values[0], values[1], values[0]].enumerated() {
            if turn > 0 {
                try s.perform(.activate, on: s.element("player"))
                s.settle { on.wrappedValue == (turn == 1) }
            }
            try s.settle { try s.held(member, on: s.element("player")) == value }
            s.expect(try s.held(member, on: s.element("player")), value, "turned \(turn) times")
        }
    }

    /// A toggle's button whose label reads its state, its picture alone: the user's turn shows the picture and takes the name the
    /// label says then, its words out of sight, and turned back the first again.
    @MainActor static var aButtonsLabelFollowsItsTurn: ConformanceCase {
        let specimen = Specimens.name(ToggleContract.kind, ToggleKind.button)
        return ConformanceCase("\(specimen).itsLabelFollowsTheStateItReads", proves: [
            VerdictSubject(IconElementContract.icon, on: specimen),
        ], needs: [
            VerdictSubject(ToggleElementContract.toggled, on: specimen),
            VerdictSubject(TextAndIconElementContract.shows, on: specimen),
            VerdictSubject(VisualElementContract.accessibilityLabel, on: specimen),
        ]) { s in
            let on = State(wrappedValue: false)
            s.start {
                VStack {
                    Toggle(isOn: on.projectedValue) {
                        on.wrappedValue ? Label("Stop", icon: "test_wide.png") : Label("Play", icon: "test_dot.png")
                    }
                    .kind(.button).shows(.iconOnly).id("player")
                }
            }
            let player = try s.element("player")
            let labels: [(picture: ImageSource, name: String)] = [
                ("test_dot.png", "Play"), ("test_wide.png", "Stop"), ("test_dot.png", "Play"),
            ]
            for (turn, label) in labels.enumerated() {
                if turn > 0 {
                    try s.perform(.toggle, on: player)
                    try s.settle { try s.held(ToggleElementContract.isOn, on: player) == (turn == 1) }
                }
                try s.settle { try s.held(VisualElementContract.accessibilityLabel, on: player) == label.name }
                s.expect(try s.held(IconElementContract.icon, on: player), label.picture, "turned \(turn) times")
                s.expect(try s.held(VisualElementContract.accessibilityLabel, on: player), label.name, "its words name it")
                s.expect(try s.held(TextAndIconElementContract.shows, on: player), .iconOnly, "its words out of sight")
            }
        }
    }

    /// A toggle standing as `specimen` - one of its forms: the user's flip is heard once and lands on the state,
    /// either way; the program's is shown and heard by nobody; it holds what the tree gives and changes.
    @MainActor static func flips(_ specimen: String) -> [ConformanceCase] {
        let form = ToggleKind.allCases.first { Specimens.name(ToggleContract.kind, $0) == specimen } ?? .automatic
        return [
            ConformanceCase("\(specimen).aUsersFlipIsHeardOnceAndTheProgramsIsNot", proves: [
                VerdictSubject(ToggleElementContract.isOn, on: specimen),
                VerdictSubject(ToggleElementContract.toggled, on: specimen),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let on = State(wrappedValue: false)
                let heard = Received<Bool>()
                s.start {
                    VStack {
                        Toggle(on.projectedValue).kind(form).onToggled { heard.values.append($0) }.id("toggle")
                        Button("Off") { on.wrappedValue = false }.id("off")
                    }
                }
                let toggle = try s.element("toggle")

                try s.perform(.toggle, on: toggle)
                s.settle { on.wrappedValue }
                s.expect(on.wrappedValue, true)
                s.expect(heard.values, [true])

                try s.perform(.activate, on: s.element("off"))
                try s.settle { try s.held(ToggleElementContract.isOn, on: toggle) == false }
                s.expect(try s.held(ToggleElementContract.isOn, on: toggle), false, "the state the button wrote reached it")
                s.turn()
                s.expect(heard.values, [true], "and nobody heard it as the user's")
            },
            ConformanceCase("\(specimen).aUsersFlipBackIsHeardToo", proves: [
                VerdictSubject(ToggleElementContract.isOn, on: specimen),
                VerdictSubject(ToggleElementContract.toggled, on: specimen),
            ]) { s in
                let on = State(wrappedValue: true)
                let heard = Received<Bool>()
                s.start { VStack { Toggle(on.projectedValue).kind(form).onToggled { heard.values.append($0) }.id("toggle") } }
                let toggle = try s.element("toggle")
                s.expect(try s.held(ToggleElementContract.isOn, on: toggle), true, "on as the tree made it")

                try s.perform(.toggle, on: toggle)
                s.settle { !on.wrappedValue }
                try s.perform(.toggle, on: toggle)
                s.settle { on.wrappedValue }
                s.expect(heard.values, [false, true], "each flip heard once, either way")
                s.expect(try s.held(ToggleElementContract.isOn, on: toggle), true)
            },
            MemberCases.holds(ToggleElementContract.isOn, on: specimen, false, then: true),
        ]
    }
}
