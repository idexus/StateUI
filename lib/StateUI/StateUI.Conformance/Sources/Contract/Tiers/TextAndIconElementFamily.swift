// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `TextAndIconElementContract` on a host: an element showing words and a picture - a button, a toggle's button, a
/// bar's item - shows them as the tree says - both, its picture alone, its words alone - each case made for every
/// element wearing the tier; a button's words out of sight name it. A switch or a box among views shows no picture:
/// its control stands alone, its words out of sight naming it.
@_spi(Host) public enum TextAndIconElementFamily: ConformanceFamily {
    public static let name = "TextAndIconElement"

    public static var cases: [ConformanceCase] {
        // A bar's item is named by its title on every platform; a button standing for its picture by its words.
        let toggles = Specimens.forms[ToggleContract.name, default: []]
        let button = Specimens.name(ToggleContract.kind, ToggleKind.button)
        return Specimens.wearing(TextAndIconElementContract.self)
            .filter { $0 != PickerContract.name && (!toggles.contains($0) || $0 == button) }
            .flatMap { [besidePicture($0), wordsAlone($0)] }
            + [outOfSightNaming("Button"), outOfSightNaming(button), toggleButtonKeepsItsWords(button)]
            + ["Button", button].map(pictureNotFound)
            + toggles.filter { $0 != button }.flatMap { [toggleStandsAlone($0), toggleOutOfSightNaming($0)] }
            + PickerFamily.written.proving(TextAndIconElementContract.self)
    }

    /// A toggle standing as `specimen`: its words beside it, then its control alone as it says, then its words again.
    @MainActor
    static func toggleStandsAlone(_ specimen: String) -> ConformanceCase {
        let form = ToggleKind.allCases.first { Specimens.name(ToggleContract.kind, $0) == specimen } ?? .automatic
        return ConformanceCase("\(specimen).itsControlStandsAloneAsItSays", proves: [
            VerdictSubject(TextAndIconElementContract.shows, on: specimen),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let shown = State(wrappedValue: TextAndIconShown.automatic)
            s.start {
                VStack {
                    Toggle("Ruler", isOn: true).kind(form).shows(shown.wrappedValue).id("ruler")
                    Button("Alone") { shown.wrappedValue = .iconOnly }.id("alone")
                    Button("Words") { shown.wrappedValue = .textOnly }.id("words")
                }
            }
            let held = { try s.held(TextAndIconElementContract.shows, on: s.element("ruler")) }
            try s.settle { try held() == .textOnly }
            s.expect(try held(), .textOnly, "its words beside it, unsaid")

            try s.perform(.activate, on: s.element("alone"))
            try s.settle { try held() == .iconOnly }
            s.expect(try held(), .iconOnly, "its control alone")

            try s.perform(.activate, on: s.element("words"))
            try s.settle { try held() == .textOnly }
            s.expect(try held(), .textOnly, "its words beside it again")
        }
    }

    /// A toggle's button with no picture: its words stand whatever it says.
    @MainActor
    static func toggleButtonKeepsItsWords(_ specimen: String) -> ConformanceCase {
        ConformanceCase("\(specimen).itsWordsStandWithNoPictureInTheirPlace", proves: [
            VerdictSubject(TextAndIconElementContract.shows, on: specimen),
        ]) { s in
            s.start { VStack { Toggle("Ruler", isOn: true).kind(.button).shows(.iconOnly).id("ruler") } }
            let held = { try s.held(TextAndIconElementContract.shows, on: s.element("ruler")) }
            try s.settle { try held() == .textOnly }
            s.expect(try held(), .textOnly, "its words, no picture standing in their place")
        }
    }

    /// A button or a toggle's button given a picture the host finds none of: no picture stands in its words' place,
    /// so its words stand, whatever it says.
    @MainActor
    static func pictureNotFound(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).itsWordsStandWhereItsPictureIsNotFound", proves: [
            VerdictSubject(TextAndIconElementContract.shows, on: element),
        ]) { s in
            s.start {
                VStack {
                    if element == "Button" {
                        Button(label: { Label("Save", icon: "no_such_picture.png") }).shows(.iconOnly).id("save")
                    } else {
                        Toggle(isOn: false) { Label("Save", icon: "no_such_picture.png") }.kind(.button).shows(.iconOnly).id("save")
                    }
                }
            }
            let held = { try s.held(TextAndIconElementContract.shows, on: s.element("save")) }
            try s.settle { try held() == .textOnly }
            s.expect(try held(), .textOnly, "its words, no picture found to stand in their place")
        }
    }

    /// A toggle standing as `specimen` with its words out of sight: they name it.
    @MainActor
    static func toggleOutOfSightNaming(_ specimen: String) -> ConformanceCase {
        let form = ToggleKind.allCases.first { Specimens.name(ToggleContract.kind, $0) == specimen } ?? .automatic
        return ConformanceCase("\(specimen).itsWordsOutOfSightNameIt", proves: [
            VerdictSubject(TextAndIconElementContract.shows, on: specimen),
        ], needs: [VerdictSubject(VisualElementContract.accessibilityLabel, on: specimen)]) { s in
            s.start { VStack { Toggle("Ruler", isOn: true).kind(form).shows(.iconOnly).id("ruler") } }
            try s.settle { try s.held(VisualElementContract.accessibilityLabel, on: s.element("ruler")) == "Ruler" }
            s.expect(try s.held(VisualElementContract.accessibilityLabel, on: s.element("ruler")), "Ruler", "its words name it")
        }
    }

    /// Its words out of sight name it to assistive technology.
    @MainActor
    static func outOfSightNaming(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).itsWordsOutOfSightNameIt", proves: [
            VerdictSubject(TextAndIconElementContract.shows, on: element),
        ], needs: [VerdictSubject(VisualElementContract.accessibilityLabel, on: element)]) { s in
            s.start { standing(element, shows: .iconOnly, beside: []) }
            try s.settle { try s.held(VisualElementContract.accessibilityLabel, on: s.element("save")) == "Save" }
            s.expect(try s.held(VisualElementContract.accessibilityLabel, on: s.element("save")), "Save", "its words name it")
        }
    }

    /// Its words stand beside its picture, then the picture stands alone.
    @MainActor
    static func besidePicture(_ element: String) -> ConformanceCase {
        turning(element, "itsWordsStandBesideItsPictureAsItSays", from: (.textAndIcon, "words beside it"),
                to: (.iconOnly, "the picture alone"))
    }

    /// Its picture stands alone, then its words stand alone - neither beside the other.
    @MainActor
    static func wordsAlone(_ element: String) -> ConformanceCase {
        turning(element, "itsWordsStandAloneAsItSays", from: (.iconOnly, "the picture alone"),
                to: (.textOnly, "the words alone"))
    }

    /// `element` shows `first`, then - a button beside it pressed - `then`, as the host shows them.
    @MainActor
    static func turning(
        _ element: String, _ name: String, from first: (TextAndIconShown, String), to then: (TextAndIconShown, String)
    ) -> ConformanceCase {
        ConformanceCase("\(element).\(name)", proves: [
            VerdictSubject(TextAndIconElementContract.shows, on: element),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let shown = State(wrappedValue: first.0)
            s.start {
                standing(
                    element, shows: shown.wrappedValue,
                    beside: [Button("Change") { shown.wrappedValue = then.0 }.id("change")])
            }
            let held = { try s.held(TextAndIconElementContract.shows, on: s.element("save")) }
            try s.settle { try held() == first.0 }
            s.expect(try held(), first.0, first.1)

            try s.perform(.activate, on: s.element("change"))
            try s.settle { try held() == then.0 }
            s.expect(try held(), then.0, then.1)
        }
    }

    /// "Save" of `element`'s kind with a picture, showing as `shows` says, `beside` views of its page: a button or a
    /// toggle's button among views, a bar's item on its page's bar over a stack.
    @MainActor
    static func standing(_ element: String, shows: TextAndIconShown, beside: [any View]) -> AnyView {
        let page = { (items: @escaping @MainActor () -> [ToolbarButton], toggles: @escaping @MainActor () -> [ToolbarToggle]) in
            AnyView(NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                DeclaringPage(beside: beside, key: "\(shows)", items, toggles: toggles)
            } destination: { _ in Text("Pushed") })
        }
        switch element {
        case "ToolbarButton":
            return page({ [ToolbarButton("Save").icon("test_dot.png").shows(shows).id("save")] }, { [] })
        case "ToolbarToggle":
            return page({ [] }, { [ToolbarToggle("Save", isOn: false).icon("test_dot.png").shows(shows).id("save")] })
        case Specimens.name(ToggleContract.kind, ToggleKind.button):
            let toggle = Toggle(isOn: false) { Label("Save", icon: "test_dot.png") }.kind(.button).shows(shows).id("save")
            return AnyView(VStack { Beside([toggle] + beside) })
        default:
            return AnyView(VStack { Beside([Button(label: { Label("Save", icon: "test_dot.png") }).shows(shows).id("save")] + beside) })
        }
    }
}
