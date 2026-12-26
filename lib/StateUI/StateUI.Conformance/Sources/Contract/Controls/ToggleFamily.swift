// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `ToggleContract` on a host: a toggle is made as the form its kind says, the automatic one being one of the others,
/// and another form makes it anew on the state it holds, with its words. What it holds and hears is its tier's, on
/// each form (`ToggleElementFamily`).
@_spi(Host) public enum ToggleFamily: ConformanceFamily {
    public static let name = "Toggle"

    public static var cases: [ConformanceCase] {
        [
            MemberCases.standsAlone("Toggle"),
            ConformanceCase("theAutomaticFormIsOneOfTheOthers", proves: [
                VerdictSubject(ToggleContract.kind),
            ]) { s in
                s.start {
                    VStack {
                        Toggle("Unsaid", isOn: false).id("unsaid")
                        Toggle("Automatic", isOn: false).kind(.automatic).id("automatic")
                    }
                }
                let unsaid = try s.held(ToggleContract.kind, on: s.element("unsaid"))
                s.expect(unsaid.map { [ToggleKind.switch, .checkbox].contains($0) }, true, "a switch or a check box")
                s.expect(try s.held(ToggleContract.kind, on: s.element("automatic")), unsaid, "the same said or unsaid")
            },
            ConformanceCase("anotherFormMakesItAnewOnItsState", proves: [
                VerdictSubject(ToggleContract.kind),
            ], needs: [
                VerdictSubject(ToggleElementContract.isOn, on: ToggleContract.self),
                VerdictSubject(ToggleElementContract.toggled, on: ToggleContract.self),
                VerdictSubject(TextElementContract.text, on: ToggleContract.self),
                VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
            ]) { s in
                let on = State(wrappedValue: false)
                let form = State(wrappedValue: ToggleKind.switch)
                let heard = Received<Bool>()
                s.start {
                    VStack {
                        Toggle("Wi-Fi", isOn: on.projectedValue).kind(form.wrappedValue)
                            .onToggled { heard.values.append($0) }.id("toggle")
                        Button("Box") { form.wrappedValue = .checkbox }.id("box")
                    }
                }
                try s.perform(.toggle, on: s.element("toggle"))
                s.settle { on.wrappedValue }

                try s.perform(.activate, on: s.element("box"))
                try s.settle { try s.held(ToggleContract.kind, on: s.element("toggle")) == .checkbox }
                let box = try s.element("toggle")
                s.expect(try s.held(ToggleContract.kind, on: box), .checkbox, "made anew as a check box")
                s.expect(try s.held(ToggleElementContract.isOn, on: box), true, "on the state it holds")
                s.expect(try s.held(TextElementContract.text, on: box), "Wi-Fi", "with its words")

                try s.perform(.toggle, on: box)
                s.settle { !on.wrappedValue }
                s.expect(heard.values, [true, false], "each flip heard once, the new control's too")
            },
        ] + ToggleForm.allCases.map(isMade(as:)) + [ToggleForm.switch, .checkbox].map(showsLongWords(as:))
    }

    /// A toggle of `form` with less room than its words take in one line stands them on more, none of them cut away.
    @MainActor static func showsLongWords(as form: ToggleForm) -> ConformanceCase {
        ConformanceCase("\(form)StandsLongWordsOnMoreLines", proves: [
            VerdictSubject(ToggleContract.self),
        ], needs: [
            VerdictSubject(ViewContract.layoutFrame, on: ToggleContract.self),
        ]) { s in
            let (short, long) = (Received<[Double]>(), Received<[Double]>())
            s.start(reducesMotion: true) {
                VStack {
                    Toggle("Wi-Fi", isOn: true).kind(form.kind).width(200)
                        .hearsLayoutFrame { short.values.append($0) }.id("short")
                    Toggle("Read the rectangle the page measured into the second state too", isOn: true).kind(form.kind)
                        .width(200).hearsLayoutFrame { long.values.append($0) }.id("long")
                }
            }
            let height = { (frames: Received<[Double]>) in frames.values.last?[3] ?? 0 }
            s.settle { height(short) > 0 && height(long) > height(short) }
            s.expect(height(short) > 0, true, "a short one stands")
            s.expect(height(long) > height(short), true, "\(height(long)) for the long words, \(height(short)) for one line")
        }
    }

    /// A toggle of `form` is made as that control, on with its words; a press turns it off once, its words kept.
    @MainActor static func isMade(as form: ToggleForm) -> ConformanceCase {
        ConformanceCase("\(form)IsMadeAsItsOwnControl", proves: [
            VerdictSubject(ToggleContract.kind),
        ], needs: [
            VerdictSubject(ToggleElementContract.isOn, on: ToggleContract.self),
            VerdictSubject(ToggleElementContract.toggled, on: ToggleContract.self),
            VerdictSubject(TextElementContract.text, on: ToggleContract.self),
        ]) { s in
            let on = State(wrappedValue: true)
            let heard = Received<Bool>()
            s.start {
                VStack {
                    Toggle("Wi-Fi", isOn: on.projectedValue).kind(form.kind)
                        .onToggled { heard.values.append($0) }.id("toggle")
                }
            }
            let toggle = try s.element("toggle")

            s.expect(try s.held(ToggleContract.kind, on: toggle), form.kind)
            s.expect(try s.held(ToggleElementContract.isOn, on: toggle), true)
            s.expect(try s.held(TextElementContract.text, on: toggle), "Wi-Fi")

            try s.perform(.toggle, on: toggle)
            s.settle { !on.wrappedValue }
            s.expect(heard.values, [false], "a press turns it off once")
            try s.settle { try s.held(ToggleElementContract.isOn, on: toggle) == false }
            s.expect(try s.held(ToggleElementContract.isOn, on: toggle), false, "off as its state")
            s.expect(try s.held(TextElementContract.text, on: toggle), "Wi-Fi", "its words kept as it turns")
        }
    }
}
