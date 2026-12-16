// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The forms a toggle holding content stands in - a switch, a box and a button - each case of a toggle's content
/// running for each, as a host stands another native control for each.
enum ToggleContentForm: CaseIterable {
    case `switch`, checkbox, button

    var kind: ToggleKind {
        switch self {
        case .switch: .switch
        case .checkbox: .checkbox
        case .button: .button
        }
    }

    /// A case's name for the form: the toggle's, then the form's.
    func name(_ base: String) -> String {
        "Toggle.\(kind).\(base)"
    }
}

/// A setting whose content a state takes away and gives back.
private struct SettingRow: View {
    let form: ToggleContentForm
    let holds: State<Bool>
    let on: State<Bool>
    var heard = Received<Bool>()

    var body: some View {
        VStack {
            if holds.wrappedValue {
                Toggle("Notifications", isOn: on.projectedValue) {
                    VStack {
                        Text("Notifications").id("words")
                        Text("Sound and badge").id("part").controlState(.off, of: Toggle.self) { $0.opacity(0.5) }
                    }
                    .id("content")
                }
                .kind(form.kind)
                .id("row")
                .onToggled { heard.values.append($0) }
            } else {
                Toggle("Notifications", isOn: on.projectedValue).kind(form.kind).id("row")
            }
        }
        .alignment(horizontal: .start)
    }
}

/// A toggle's content: a part of it follows the toggle's value, the toggle is named by its words with its content
/// out of a reader's way, and shows its words again once the content goes; its content stands in it, and it turns
/// once as the user turns it - each case for a switch, a box and a button.
/// Design: docs/design/views/controls.md#a-controls-own-content
enum ToggleContentCases {
    private static let shows = VerdictSubject(ControlContentElementContract.showsContent, on: ToggleContract.self)
    private static let stands = VerdictSubject(ControlContentContract.self)
    private static let turns = VerdictSubject(ToggleElementContract.toggled, on: ToggleContract.self)

    /// The cases proving the toggle stands its content: its part, its name, its words once it goes.
    @MainActor
    static var showing: [ConformanceCase] {
        ToggleContentForm.allCases.flatMap { [follows($0), hovered($0), named($0), gone($0)] }
    }

    /// The cases proving the content stands in the toggle, which turns as the user turns it.
    @MainActor
    static var standing: [ConformanceCase] {
        ToggleContentForm.allCases.map(turnsWithIt)
    }

    /// A part of the content wears its look while its toggle is off and its own once the user turns it on.
    @MainActor
    static func follows(_ form: ToggleContentForm) -> ConformanceCase {
        ConformanceCase(form.name("aPartFollowsItsTogglesValue"), proves: [shows], needs: [
            turns, VerdictSubject(VisualElementContract.opacity, on: TextContract.self),
        ]) { s in
            let (holds, on) = (State(wrappedValue: true), State(wrappedValue: false))
            s.start { SettingRow(form: form, holds: holds, on: on) }
            let part = try s.element("part")
            try s.settle { try s.place(of: part).width > 0 }
            try s.settle { abs((try s.held(VisualElementContract.opacity, on: part) ?? 1) - 0.5) < 0.01 }
            s.expect(try s.held(VisualElementContract.opacity, on: part), 0.5, within: 0.01, "the part while it is off")

            try s.perform(.toggle, on: s.element("row"))
            try s.settle { try s.held(VisualElementContract.opacity, on: part) == 1 }
            s.expect(try s.held(VisualElementContract.opacity, on: part), 1, "turned on, its own look")
            s.expect(on.wrappedValue, true, "turned")
        }
    }

    /// A part of the content wears its look while the pointer stands over its toggle, as the host reports it.
    @MainActor
    static func hovered(_ form: ToggleContentForm) -> ConformanceCase {
        ConformanceCase(form.name("aPartFollowsThePointerOverItsToggle"), proves: [shows], needs: [
            VerdictSubject(VisualElementContract.opacity, on: TextContract.self),
        ]) { s in
            s.start {
                VStack {
                    Toggle("Notifications", isOn: false) {
                        Text("Notifications").id("part").controlState(.hovered, of: Toggle.self) { $0.opacity(0.7) }
                    }
                    .kind(form.kind)
                    .id("row")
                }
                .alignment(horizontal: .start)
            }
            let (row, part) = (try s.element("row"), try s.element("part"))
            try s.settle { try s.place(of: part).width > 0 }
            try s.perform(.hover(at: Point(x: 4, y: 4)), on: row)
            // The look moves there as its animation does: read once it stands.
            try s.settle { abs((try s.held(VisualElementContract.opacity, on: part) ?? 1) - 0.7) < 0.01 }
            s.expect(try s.held(VisualElementContract.opacity, on: part), 0.7, within: 0.01, "the part with the pointer over its toggle")
        }
    }

    /// The toggle's words name it, its content out of a screen reader's way with all it holds.
    @MainActor
    static func named(_ form: ToggleContentForm) -> ConformanceCase {
        ConformanceCase(form.name("itsWordsNameItWithItsContentOutOfAReadersWay"), proves: [shows], needs: [
            VerdictSubject(VisualElementContract.accessibilityLabel, on: ToggleContract.self),
            VerdictSubject(VisualElementContract.accessibilityPresence, on: StackContract.self),
        ]) { s in
            s.start { SettingRow(form: form, holds: State(wrappedValue: true), on: State(wrappedValue: false)) }
            let (row, content) = (try s.element("row"), try s.element("content"))
            try s.settle { try s.place(of: content).width > 0 }
            try s.settle { try s.held(VisualElementContract.accessibilityLabel, on: row) == "Notifications" }
            s.expect(try s.held(VisualElementContract.accessibilityLabel, on: row), "Notifications", "its words name it")
            s.expect(try s.held(VisualElementContract.accessibilityPresence, on: content), .hiddenWithContents,
                     "its content out of a reader's way with all it holds")
        }
    }

    /// Content gone, the toggle shows its words and turns still; given back, its content stands again.
    @MainActor
    static func gone(_ form: ToggleContentForm) -> ConformanceCase {
        ConformanceCase(form.name("contentGoneTheToggleShowsItsWords"), proves: [shows], needs: [
            turns, VerdictSubject(TextElementContract.text, on: ToggleContract.self),
        ]) { s in
            let (holds, on) = (State(wrappedValue: true), State(wrappedValue: false))
            s.start { SettingRow(form: form, holds: holds, on: on) }
            try s.settle { try s.place(of: s.element("words")).width > 0 }

            holds.wrappedValue = false
            try s.settle { try !s.isShown("words") }
            try s.settle { try s.held(TextElementContract.text, on: s.element("row")) == "Notifications" }
            s.expect(try s.held(TextElementContract.text, on: s.element("row")), "Notifications", "its words again")
            try s.settle { try s.place(of: s.element("row")).width > 0 }
            try s.perform(.toggle, on: s.element("row"))
            s.settle { on.wrappedValue }
            s.expect(on.wrappedValue, true, "and it turns still")

            holds.wrappedValue = true
            try s.settle { try s.isShown("words") }
            s.expect(try s.place(of: s.element("words")).width > 0, true, "content given back stands again")
        }
    }

    /// The content's parts stand inside the toggle, and the toggle turns once as the user turns it, its content
    /// standing.
    @MainActor
    static func turnsWithIt(_ form: ToggleContentForm) -> ConformanceCase {
        ConformanceCase(form.name("aTogglesContentStandsInItAsItTurns"), proves: [stands], needs: [turns]) { s in
            let (holds, on, heard) = (State(wrappedValue: true), State(wrappedValue: false), Received<Bool>())
            s.start { SettingRow(form: form, holds: holds, on: on, heard: heard) }
            let (row, words) = (try s.element("row"), try s.element("words"))
            try s.settle { try s.place(of: words).width > 0 }
            let (outer, inner) = (try s.place(of: row), try s.place(of: words))
            s.expect(
                inner.x >= outer.x - 1 && inner.y >= outer.y - 1 && inner.x + inner.width <= outer.x + outer.width + 1
                    && inner.y + inner.height <= outer.y + outer.height + 1,
                true, "its words inside the toggle: \(inner) in \(outer)")

            try s.perform(.toggle, on: row)
            s.settle { on.wrappedValue }
            s.turn()
            s.expect(heard.values, [true], "turned once")
            s.expect(try s.place(of: s.element("words")).width > 0, true, "its content standing as it turns")
        }
    }
}
