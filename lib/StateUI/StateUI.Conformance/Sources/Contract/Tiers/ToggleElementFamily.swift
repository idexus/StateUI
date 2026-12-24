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
            flips(specimen) + [
                MemberCases.holds(ToggleElementContract.offIcon, on: specimen, "test_dot.png", then: "test_wide.png",
                                  with: [Write(TextElementContract.text, "Ruler")]),
            ]
        } + [
            aButtonsTurnShowsItsOtherPicture,
            ConformanceCase("MenuToggle.anEntryShowsItsOffPictureWhileOff", proves: [
                VerdictSubject(ToggleElementContract.offIcon, on: MenuToggleContract.self),
            ], needs: [
                VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
                VerdictSubject(IconElementContract.icon, on: "MenuToggle"),
            ]) { s in
                let on = State(wrappedValue: false)
                s.start {
                    VStack {
                        Text("Row").contextMenu {
                            MenuToggle("Ruler", isOn: on.wrappedValue).icon("test_wide.png").offIcon("test_dot.png")
                                .id("ruler")
                        }.id("row")
                        Button("Change") { on.wrappedValue.toggle() }.id("change")
                    }
                }
                let ruler = try s.element("ruler")
                try s.settle { try s.held(IconElementContract.icon, on: ruler) == "test_dot.png" }
                s.expect(try s.held(IconElementContract.icon, on: ruler), "test_dot.png", "off, its off picture")

                try s.perform(.activate, on: s.element("change"))
                try s.settle { try s.held(IconElementContract.icon, on: ruler) == "test_wide.png" }
                s.expect(try s.held(IconElementContract.icon, on: ruler), "test_wide.png", "on, its icon")
            },
            ConformanceCase("ToolbarToggle.anItemShowsItsOffPictureWhileOff", proves: [
                VerdictSubject(ToggleElementContract.offIcon, on: ToolbarToggleContract.self),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let on = State(wrappedValue: false)
                s.start {
                    ToolbarToggleFamily.page(beside: [Button("Change") { on.wrappedValue.toggle() }.id("change")],
                              key: "\(on.wrappedValue)") {
                        [ToolbarToggle("Ruler", isOn: on.wrappedValue).icon("test_wide.png").offIcon("test_dot.png").id("ruler")]
                    }
                }
                try s.settle { try s.held(IconElementContract.icon, on: s.element("ruler")) == "test_dot.png" }
                s.expect(try s.held(IconElementContract.icon, on: s.element("ruler")), "test_dot.png", "off, its own")

                try s.perform(.activate, on: s.element("change"))
                try s.settle { try s.held(IconElementContract.icon, on: s.element("ruler")) == "test_wide.png" }
                s.expect(try s.held(IconElementContract.icon, on: s.element("ruler")), "test_wide.png", "on, its on picture")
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

    /// A toggle's button showing its pictures alone: the user's turn shows the picture of the state it turned to,
    /// keeps its words out of sight and its name, and turned back shows the other again.
    @MainActor static var aButtonsTurnShowsItsOtherPicture: ConformanceCase {
        let specimen = Specimens.name(ToggleContract.kind, ToggleKind.button)
        return ConformanceCase("\(specimen).aUsersTurnShowsItsOtherPicture", proves: [
            VerdictSubject(ToggleElementContract.offIcon, on: specimen),
        ], needs: [
            VerdictSubject(ToggleElementContract.toggled, on: specimen),
            VerdictSubject(TextAndIconElementContract.shows, on: specimen),
            VerdictSubject(VisualElementContract.accessibilityLabel, on: specimen),
        ]) { s in
            let on = State(wrappedValue: false)
            s.start {
                VStack {
                    Toggle(isOn: on.projectedValue) { Label("Ruler", icon: "test_wide.png") }.offIcon("test_dot.png").kind(.button)
                        .shows(.iconOnly).id("ruler")
                }
            }
            let ruler = try s.element("ruler")
            try s.settle { try s.held(IconElementContract.icon, on: ruler) == "test_dot.png" }
            s.expect(try s.held(IconElementContract.icon, on: ruler), "test_dot.png", "off, its off picture")

            try s.perform(.toggle, on: ruler)
            try s.settle { try s.held(ToggleElementContract.isOn, on: ruler) == true }
            try s.settle { try s.held(IconElementContract.icon, on: ruler) == "test_wide.png" }
            s.expect(try s.held(IconElementContract.icon, on: ruler), "test_wide.png", "turned on, its on picture")
            s.expect(try s.held(TextAndIconElementContract.shows, on: ruler), .iconOnly, "its words still out of sight")
            s.expect(try s.held(VisualElementContract.accessibilityLabel, on: ruler), "Ruler", "its words still name it")

            try s.perform(.toggle, on: ruler)
            try s.settle { try s.held(ToggleElementContract.isOn, on: ruler) == false }
            try s.settle { try s.held(IconElementContract.icon, on: ruler) == "test_dot.png" }
            s.expect(try s.held(IconElementContract.icon, on: ruler), "test_dot.png", "turned back, its off picture")
            s.expect(try s.held(TextAndIconElementContract.shows, on: ruler), .iconOnly, "its words out of sight")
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
