// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A setting whose label reads its state, wherever it stands: the user's turn writes the state, the label is described
/// again, and the host shows the words and the picture it says then. Each case proves under the family of what it reads.
@MainActor enum ToggleLabelCases {
    static var written: [ConformanceCase] {
        [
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
        ]
    }

    /// A setting whose label reads its state - "Play" with one picture while off, "Stop" with another while on - placed by
    /// `page`: `member` is held as the label says it in either state, turned by the user and back.
    private static func labelFollows<Owner, Value: HostRepresentable & Equatable>(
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
    private static var aButtonsLabelFollowsItsTurn: ConformanceCase {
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
}
