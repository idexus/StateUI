// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `ToolbarButtonContract` on a host: an item on the visible page's bar runs its handler when chosen - on the bar or in
/// its overflow alike - its words beside its picture where it says so.
@_spi(Host) public enum ToolbarButtonFamily: ConformanceFamily {
    public static let name = "ToolbarButton"

    public static var cases: [ConformanceCase] { written.proving(ToolbarButtonContract.self) }

    /// Every case written for the contract: its own, and its tiers' members their families take up.
    @MainActor static var written: [ConformanceCase] {
        [
            ConformanceCase("anItemChosenRunsItsHandler", proves: [
                VerdictSubject(ToolbarButtonContract.self),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: "ToolbarButton")]) { s in
                let heard = Received<String>()
                s.start {
                    Self.page {
                        [
                            ToolbarButton("Save").onClicked { heard.values.append("save") }.id("save"),
                            ToolbarButton("Delete").placement(at: .overflow).onClicked { heard.values.append("delete") }
                                .id("delete"),
                        ]
                    }
                }

                try s.perform(.activate, on: s.element("save"))
                s.settle { heard.values == ["save"] }
                try s.perform(.activate, on: s.element("delete"))
                s.settle { heard.values.count == 2 }
                s.expect(heard.values, ["save", "delete"], "on the bar and in its overflow alike")
            },
            // A picker on a bar: its button says the selected value; a row chosen in its menu writes the selection,
            // and the button says the new one.
            ConformanceCase("aPickerOnABarSaysTheValueItsMenuChooses", proves: [
                VerdictSubject(TextElementContract.text, on: ToolbarButtonContract.self),
            ], needs: [VerdictSubject(ChoiceElementContract.selectedIndex, on: MenuPickerContract.self)]) { s in
                let size = State(wrappedValue: "M")
                s.start {
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        Text("Page").toolbar { Picker(["S", "M", "L"], selection: size.projectedValue).id("size") }
                    } destination: { _ in Text("Pushed") }
                }
                let button = try s.element("size")
                try s.settle { try s.held(TextElementContract.text, on: button) == "M" }
                s.expect(try s.held(TextElementContract.text, on: button), "M", "the selected value")

                try s.perform(.choose(2), on: s.element(ofType: MenuPickerContract.nodeType))
                s.settle { size.wrappedValue == "L" }
                s.expect(size.wrappedValue, "L", "the row chosen written")
                try s.settle { try s.held(TextElementContract.text, on: button) == "L" }
                s.expect(try s.held(TextElementContract.text, on: button), "L", "the button says it")
            },
            // Its picture is the selected value's: a value with none, and none selected, leave the button without one.
            ConformanceCase("aPickersButtonOnABarShowsTheSelectedValuesPicture", proves: [
                VerdictSubject(TextElementContract.text, on: ToolbarButtonContract.self),
            ], needs: [VerdictSubject(IconElementContract.icon, on: ToolbarButtonContract.self)]) { s in
                let place = State<String?>(wrappedValue: "Home")
                s.start {
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        Text("Page").toolbar {
                            Picker(["Home", "Other"], selection: place.projectedValue) {
                                Label($0, icon: $0 == "Home" ? "test_dot.png" : nil)
                            }
                            .placeholder("Place").id("place")
                        }
                    } destination: { _ in Text("Pushed") }
                }
                let button = try s.element("place")
                let shown = { (try s.held(TextElementContract.text, on: button), try s.held(IconElementContract.icon, on: button)) }
                for (value, words) in [("Home", "Home"), ("Other", "Other"), ("Home", "Home"), (nil, "Place")] as [(String?, String)] {
                    place.wrappedValue = value
                    let picture: ImageSource? = value == "Home" ? "test_dot.png" : nil
                    try s.settle { try shown() == (words, picture) }
                    s.expect(try shown().0, words, "the value's words")
                    s.expect(try shown().1, picture, "\(words)'s picture")
                }
            },
            ConformanceCase("anItemAfterRoomIsChosenAsItself", proves: [
                VerdictSubject(ToolbarButtonContract.self),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: "ToolbarButton")]) { s in
                let heard = Received<String>()
                s.start {
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        Text("Page").toolbar {
                            Button("Cut") { heard.values.append("cut") }.id("cut")
                            Spacer()
                            Button("Paste") { heard.values.append("paste") }.id("paste")
                        }
                    } destination: { _ in Text("Pushed") }
                }

                try s.perform(.activate, on: s.element("paste"))
                s.settle { heard.values == ["paste"] }
                s.expect(heard.values, ["paste"], "room before it, kept by the bar or left out, moves no press")
            },
            // A link given its place: behind the overflow, chosen, it opens its address.
            ConformanceCase("aPlacedLinkOpensItsAddressFromTheOverflow", proves: [
                VerdictSubject(ToolbarButtonContract.self),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: "ToolbarButton")]) { s in
                s.start {
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        Text("Page").toolbar {
                            Button("Save") {}.id("save")
                            Link("Swift", address: "https://www.swift.org/about").id("link").placement(at: .overflow)
                        }
                    } destination: { _ in Text("Pushed") }
                }

                try s.perform(.activate, on: s.element("link"))
                try s.settle { try s.launched() == ["https://www.swift.org/about"] }
                s.expect(try s.launched(), ["https://www.swift.org/about"], "its address opened from the overflow")
            },
        ]
    }

    /// A page inside a navigation stack declaring `items` for its bar - again whenever `key` changes - with words and
    /// what stands `beside` them.
    @MainActor
    static func page(
        beside: [any View] = [], key: String = "", _ items: @escaping @MainActor () -> [ToolbarButton]
    ) -> some View {
        NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
            DeclaringPage(beside: beside.map { $0 }, key: key, items)
        } destination: { _ in Text("Pushed") }
    }
}
