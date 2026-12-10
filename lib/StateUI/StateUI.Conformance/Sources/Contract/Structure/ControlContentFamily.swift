// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `ControlContentContract` on a host: the views a control holds stand inside it in place of its words and take the
/// room it is given, a press on them is the control's, and its action runs once - for a button, for a menu's
/// button, whose menu stands beside its content, and for a button with a menu apart.
@_spi(Host) public enum ControlContentFamily: ConformanceFamily {
    public static let name = "ControlContent"

    private static let proves = [VerdictSubject(ControlContentContract.self)]

    public static var cases: [ConformanceCase] {
        ContentHolder.allCases.flatMap { [stands($0), takesTheRoom($0), wearsItsOwnLook($0), pressed($0)] }
            + ToggleContentCases.standing + LinkContentCases.standing
    }

    /// The content's parts stand inside the control, laid out as their own layout says.
    @MainActor
    static func stands(_ form: ContentHolder) -> ConformanceCase {
        ConformanceCase(form.name("aControlsContentStandsInIt"), proves: proves) { s in
            s.start {
                VStack {
                    form.control("Account", id: "row") {
                        VStack {
                            Text("Account").id("words")
                            Text("Manage your profile").id("detail")
                        }
                    }
                }
                .horizontalAlignment(.start)
            }
            let (row, words, detail) = (try s.element("row"), try s.element("words"), try s.element("detail"))
            try s.settle { try s.place(of: detail).width > 0 }
            let outer = try s.place(of: row)
            for (part, name) in [(words, "its words"), (detail, "its detail")] {
                let inner = try s.place(of: part)
                s.expect(
                    inner.x >= outer.x - 1 && inner.y >= outer.y - 1 && inner.x + inner.width <= outer.x + outer.width + 1
                        && inner.y + inner.height <= outer.y + outer.height + 1,
                    true, "\(name) inside the control: \(inner) in \(outer)")
            }
            s.expect(try s.place(of: detail).y >= s.place(of: words).y + s.place(of: words).height - 1, true,
                     "laid out as its own layout says: the detail under the words")
        }
    }

    /// A control wider than its content asks hands its content that room, clear of the arrow its menu opens by.
    @MainActor
    static func takesTheRoom(_ form: ContentHolder) -> ConformanceCase {
        ConformanceCase(form.name("aControlsContentTakesTheRoomTheControlIsGiven"), proves: proves) { s in
            s.start {
                VStack {
                    form.control("Account", id: "row", width: 300) {
                        HStack {
                            Text("Account").id("words")
                            Spacer()
                            Text("Open").id("end")
                        }
                    }
                }
                .horizontalAlignment(.start)
            }
            let (row, words, end) = (try s.element("row"), try s.element("words"), try s.element("end"))
            try s.settle { try s.place(of: end).width > 0 }
            let (outer, first, last) = (try s.place(of: row), try s.place(of: words), try s.place(of: end))
            s.expect(abs(outer.width - 300) <= 1, true, "the control as wide as it is told: \(outer)")
            s.expect(last.x - first.x - first.width >= 80, true,
                     "its content as wide as the control's inside, the spacer between its parts: \(first), \(last) in \(outer)")
            s.expect(
                first.x - outer.x <= 48 && outer.x + outer.width - last.x - last.width <= 48 + form.arrowRoom, true,
                "its parts at the control's two edges: \(first), \(last) in \(outer)")
        }
    }

    /// What the control gives its words - their size, their weight, their spacing - is its words' alone: the same
    /// words in its content and on the page beside it measure the same.
    @MainActor
    static func wearsItsOwnLook(_ form: ContentHolder) -> ConformanceCase {
        ConformanceCase(form.name("aControlsContentWearsNoneOfItsWordsLook"), proves: proves) { s in
            s.start {
                VStack {
                    form.control("Account", id: "row", lettered: true) {
                        VStack { Text("Manage your profile").id("inside").horizontalAlignment(.start) }
                    }
                    Text("Manage your profile").id("outside").horizontalAlignment(.start)
                }
                .horizontalAlignment(.start)
            }
            let (inside, outside) = (try s.element("inside"), try s.element("outside"))
            try s.settle { try s.place(of: inside).width > 0 && s.place(of: outside).width > 0 }
            let (held, page) = (try s.place(of: inside), try s.place(of: outside))
            s.expect(abs(held.width - page.width) <= 1 && abs(held.height - page.height) <= 1, true,
                     "its content's words as the page's own: \(held.width) x \(held.height) in the control, "
                         + "\(page.width) x \(page.height) beside it")
        }
    }

    /// A press on the content is the control's; its click is its own action once, and its menu stands beside.
    @MainActor
    static func pressed(_ form: ContentHolder) -> ConformanceCase {
        ConformanceCase(form.name("aPressOnAControlsContentIsTheControls"), proves: proves, needs: [
            VerdictSubject(PressElementContract.pressed, on: ButtonContract.self),
            VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
        ] + form.needs) { s in
            let heard = Received<String>()
            s.start {
                VStack {
                    form.control(
                        "Account", id: "row", action: { heard.values.append("opened") },
                        pressed: { heard.values.append("pressed") }, entry: { heard.values.append("entry") }
                    ) { Text("My account").id("words") }
                }
                .horizontalAlignment(.start)
            }
            let (row, words) = (try s.element("row"), try s.element("words"))
            try s.settle { try s.place(of: words).width > 0 }
            let (outer, inner) = (try s.place(of: row), try s.place(of: words))
            let onWords = Point(x: inner.x - outer.x + inner.width / 2, y: inner.y - outer.y + inner.height / 2)

            try s.perform(.pressDown(at: onWords), on: row)
            s.settle { heard.values == ["pressed"] }
            s.expect(heard.values, ["pressed"], "a press on its content is the control's")
            try s.perform(.lift(at: onWords), on: row)
            s.turn()

            heard.values = []
            if form.clicks {
                try s.perform(.activate, on: row)
                s.settle { heard.values.contains("opened") }
                s.turn()
                s.expect(heard.values.filter { $0 == "opened" }, ["opened"], "its action, once")
            }
            guard form != .button else { return }
            heard.values = []
            s.expect(try s.buttonMenu(of: row), "Entry", "its menu stands beside its content")
            try s.perform(.activate, on: s.element("entry"))
            s.settle { heard.values.contains("entry") }
            // A host whose menu a press opens hears that press too: what the entry ran is counted, and the click.
            s.expect(heard.values.filter { $0 == "entry" }, ["entry"], "an entry of its menu chosen")
            s.expect(heard.values.contains("opened"), false, "its own click not run for its menu")
        }
    }
}
