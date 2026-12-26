// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `IconElementContract` on a host, on each element wearing the tier, in the place it stands.
@_spi(Host) public enum IconElementFamily: ConformanceFamily {
    public static let name = "IconElement"

    public static var cases: [ConformanceCase] {
        [
            MemberCases.holds(IconElementContract.icon, on: "Button", "test_dot.png", then: "test_wide.png",
                          with: [Write(TextElementContract.text, "Go")]),
            ConformanceCase("MenuToggle.anEntryShowsItsOnePictureInBothStates", proves: [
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

            ConformanceCase("ToolbarLabel.aLabelShowsItsPicture", proves: [VerdictSubject(IconElementContract.icon, on: ToolbarLabelContract.self)]) { s in
                s.start { ToolbarLabelFamily.page { [ToolbarLabel(Label("Saved", icon: "test_dot.png").id("saved"))] } }

                try s.settle { try s.held(IconElementContract.icon, on: s.element("saved")) == "test_dot.png" }
                s.expect(try s.held(IconElementContract.icon, on: s.element("saved")), "test_dot.png")
            },
        ] + Specimens.forms[ToggleContract.name, default: []].map {
            MemberCases.holds(IconElementContract.icon, on: $0, "test_dot.png", then: "test_wide.png",
                              with: [Write(TextElementContract.text, "Ruler")])
        } + labels + (ToggleLabelCases.written + ButtonFamily.written + ItemElementCases.written + MenuFamily.written + PageElementFamily.written)
            .proving(IconElementContract.self)
    }
}
