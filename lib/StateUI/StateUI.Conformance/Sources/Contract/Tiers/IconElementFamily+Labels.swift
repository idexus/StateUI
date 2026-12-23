// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// What a control's label says, shown by the control on a page and by the item a bar makes of it.
extension IconElementFamily {
    /// The controls taking a label, each with its picture shown among views.
    @MainActor enum Labeled: String, CaseIterable {
        case button = "Button", toggle = "Toggle", link = "Link"

        /// The control saying `title` and `icon`.
        func control(_ title: Binding<String>, _ icon: ImageSource?) -> any View {
            switch self {
            case .button: Button(action: {}) { Label(title, icon: icon) }.id("labeled")
            case .toggle: Toggle(isOn: true) { Label(title, icon: icon) }.kind(.button).id("labeled")
            case .link: Link(address: "https://stateui.dev") { Label(title, icon: icon) }.id("labeled")
            }
        }

        /// What of its picture is proved, on a page or on a bar.
        func subject(onABar: Bool) -> VerdictSubject {
            switch self {
            case .button, .link:
                VerdictSubject(IconElementContract.icon, on: onABar ? ToolbarButtonContract.nodeType.name : ButtonContract.name)
            case .toggle:
                VerdictSubject(IconElementContract.icon, on: onABar
                    ? ToolbarToggleContract.nodeType.name : Specimens.name(ToggleContract.kind, .button))
            }
        }
    }

    /// A page whose bar holds the control.
    private struct Barred: View {
        let labeled: Labeled
        let title: Binding<String>
        let icon: ImageSource?

        var body: some View {
            Text("Page").toolbar {
                switch labeled {
                case .button: Button(action: {}) { Label(title, icon: icon) }.id("labeled")
                case .toggle: Toggle(isOn: true) { Label(title, icon: icon) }.id("labeled")
                case .link: Link(address: "https://stateui.dev") { Label(title, icon: icon) }.id("labeled")
                }
            }
        }
    }

    @MainActor static var labels: [ConformanceCase] {
        Labeled.allCases.flatMap { [itsLabelsPictureGoesAndComesBack($0, onABar: false), itsLabelsPictureGoesAndComesBack($0, onABar: true)] }
    }

    /// A control's label loses its picture, takes another and changes its words: the control shows each as it stands, its words
    /// there throughout.
    @MainActor private static func itsLabelsPictureGoesAndComesBack(_ labeled: Labeled, onABar: Bool) -> ConformanceCase {
        ConformanceCase("\(labeled.rawValue).itsLabelsPictureGoesAndComesBack\(onABar ? "OnABar" : "")", proves: [
            labeled.subject(onABar: onABar),
        ]) { s in
            let (title, icon) = (State(wrappedValue: "Save"), State<ImageSource?>(wrappedValue: "test_dot.png"))
            if onABar {
                s.start {
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        Barred(labeled: labeled, title: title.projectedValue, icon: icon.wrappedValue)
                    } destination: { _ in Text("Pushed") }
                }
            } else {
                s.start { VStack { AnyView(labeled.control(title.projectedValue, icon.wrappedValue)) } }
            }
            let shown = { try s.held(IconElementContract.icon, on: s.element("labeled")) }
            let words = { try s.held(TextElementContract.text, on: s.element("labeled")) }
            for (picture, said) in [("test_dot.png", "its picture"), (nil, "gone"), ("test_wide.png", "another come")] as [(ImageSource?, String)] {
                icon.wrappedValue = picture
                try s.settle { try shown() == picture }
                s.expect(try shown(), picture, said)
                s.expect(try words(), "Save", "its words: \(said)")
            }
            title.wrappedValue = "Keep"
            try s.settle { try words() == "Keep" }
            s.expect(try words(), "Keep", "from their state")
            s.expect(try shown(), "test_wide.png", "the picture as it was")
        }
    }
}
