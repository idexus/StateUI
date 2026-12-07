// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `MenuToggleContract` on a host: a setting's entry stands checked as the tree says, and choosing it turns its state
/// over; one picture stands in both states, and an `off:` picture while it stands off.
@_spi(Host) public enum MenuToggleFamily: ConformanceFamily {
    public static let name = "MenuToggle"

    public static var cases: [ConformanceCase] {
        [
            ConformanceCase("anEntryStandsCheckedAsTheTreeSays", proves: [
                VerdictSubject(MenuToggleContract.self),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let on = State(wrappedValue: false)
                s.start {
                    VStack {
                        Text("Row").contextMenu {
                            MenuToggle("Ruler", isOn: on.wrappedValue).id("ruler")
                        }.id("row")
                        Button("Change") { on.wrappedValue.toggle() }.id("change")
                    }
                }
                let ruler = try s.element("ruler")
                s.expect(try s.held(ToggleElementContract.isOn, on: ruler), false, "made unchecked")

                try s.perform(.activate, on: s.element("change"))
                try s.settle { try s.held(ToggleElementContract.isOn, on: ruler) == true }
                s.expect(try s.held(ToggleElementContract.isOn, on: ruler), true, "checked as the tree changed it")
            },

            ConformanceCase("anEntryShowsItsOnePictureInBothStates", proves: [
                VerdictSubject(IconElementContract.icon, on: "MenuToggle"),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let on = State(wrappedValue: false)
                s.start {
                    VStack {
                        Text("Row").contextMenu {
                            MenuToggle("Ruler", isOn: on.wrappedValue).icon("test_dot.png").id("ruler")
                        }.id("row")
                        Button("Change") { on.wrappedValue.toggle() }.id("change")
                    }
                }
                let ruler = try s.element("ruler")
                try s.settle { try s.held(IconElementContract.icon, on: ruler) == "test_dot.png" }
                s.expect(try s.held(IconElementContract.icon, on: ruler), "test_dot.png", "off, its picture")

                try s.perform(.activate, on: s.element("change"))
                try s.settle { try s.held(ToggleElementContract.isOn, on: ruler) == true }
                s.expect(try s.held(IconElementContract.icon, on: ruler), "test_dot.png", "on, the same picture")
            },

            ConformanceCase("anEntryShowsItsOffPictureWhileOff", proves: [
                VerdictSubject(ToggleElementContract.offIcon, on: MenuToggleContract.self),
            ], needs: [
                VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
                VerdictSubject(IconElementContract.icon, on: "MenuToggle"),
            ]) { s in
                let on = State(wrappedValue: false)
                s.start {
                    VStack {
                        Text("Row").contextMenu {
                            MenuToggle("Ruler", isOn: on.wrappedValue).icon(on: "test_wide.png", off: "test_dot.png")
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
        ]
    }
}
