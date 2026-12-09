// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `ControlContentContract` on a host: the views a control holds stand inside it in place of its words, a press on
/// them is the control's, and its action runs once.
@_spi(Host) public enum ControlContentFamily: ConformanceFamily {
    public static let name = "ControlContent"

    public static var cases: [ConformanceCase] {
        [
            ConformanceCase("aControlsContentStandsInIt", proves: [VerdictSubject(ControlContentContract.self)]) { s in
                s.start {
                    VStack {
                        Button("Account") {}.id("row").content {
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
            },
            ConformanceCase("aControlsContentTakesTheRoomTheControlIsGiven", proves: [VerdictSubject(ControlContentContract.self)]) { s in
                s.start {
                    VStack {
                        Button("Account") {}.id("row").width(300).content {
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
                s.expect(first.x - outer.x <= 48 && outer.x + outer.width - last.x - last.width <= 48, true,
                         "its parts at the control's two edges: \(first), \(last) in \(outer)")
            },
            ConformanceCase("aPressOnAControlsContentIsTheControls", proves: [VerdictSubject(ControlContentContract.self)], needs: [
                VerdictSubject(PressElementContract.pressed, on: ButtonContract.self),
                VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
            ]) { s in
                let heard = Received<String>()
                s.start {
                    VStack {
                        Button("Account") { heard.values.append("opened") }.id("row")
                            .onPressed { heard.values.append("pressed") }
                            .content { Text("My account").id("words") }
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
                try s.perform(.activate, on: row)
                s.settle { heard.values.contains("opened") }
                s.turn()
                s.expect(heard.values.filter { $0 == "opened" }, ["opened"], "its action, once")
            },
        ]
    }
}
