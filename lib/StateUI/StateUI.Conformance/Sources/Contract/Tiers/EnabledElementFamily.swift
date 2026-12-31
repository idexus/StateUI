// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `EnabledElementContract` on a host, on each element wearing the tier, in the place it stands.
@_spi(Host) public enum EnabledElementFamily: ConformanceFamily {
    public static let name = "EnabledElement"

    public static var cases: [ConformanceCase] {
        [
            ConformanceCase("ToolbarGroup.aDisabledGroupsItemsAreOutOfReach", proves: [
                VerdictSubject(EnabledElementContract.isEnabled, on: ToolbarGroupContract.self),
            ]) { s in
                s.start {
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        Text("Page").toolbar {
                            ToolbarGroup {
                                ToolbarButton("Bold").id("bold")
                                ToolbarButton("Italic").id("italic")
                            }
                            .isEnabled(false)
                        }
                    } destination: { _ in Text("Pushed") }
                }
                let bar = { try s.bar(of: try shownPage(s)) }

                try s.settle { try bar() == "|[!bold !italic]|" }
                s.expect(try bar(), "|[!bold !italic]|")
            },
            // A branch its bound state turns off holds its controls off, and a click there raises nothing; turned on,
            // one click raises once.
            ConformanceCase("Stack.aBranchItsBoundStateDisablesTakesNoClick", proves: [
                VerdictSubject(EnabledElementContract.isEnabled, on: "Stack"),
            ], needs: [
                VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
                VerdictSubject(EnabledElementContract.isEnabled, on: ButtonContract.self),
            ]) { s in
                let enabled = State(wrappedValue: true)
                let heard = Received<String>()
                s.start {
                    VStack {
                        VStack {
                            Button("Press") { heard.values.append("pressed") }.id("press")
                        }
                        .isEnabled(enabled.projectedValue)
                        Button("Turn") {
                            enabled.wrappedValue.toggle()
                            heard.values.append(enabled.wrappedValue ? "on" : "off")
                        }
                        .id("turn")
                    }
                }
                let press = try s.element("press")

                try s.perform(.activate, on: s.element("turn"))
                try s.settle { try s.held(EnabledElementContract.isEnabled, on: press) == false }
                s.expect(try s.held(EnabledElementContract.isEnabled, on: press), false, "its control off with the branch")
                try? s.perform(.activate, on: press)
                try s.perform(.activate, on: s.element("turn"))
                try s.settle { try s.held(EnabledElementContract.isEnabled, on: press) == true }
                try s.perform(.activate, on: press)
                s.settle { heard.values.count >= 3 }
                s.expect(heard.values, ["off", "on", "pressed"], "the click in the branch off raised nothing")
            },
        ] + (VisualElementFamily.written + ItemElementCases.written + MenuFamily.written + MenuPickerFamily.written
            + ToolbarGroupFamily.written + ToolbarSearchFieldFamily.written)
            .proving(EnabledElementContract.self)
            + Specimens.wearing(LayoutElementContract.self).map(VisualElementFamily.disablingItsBranch)
    }
}
