// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
import XCTest

/// A font is a value saying the parts written, each written into its own member of the font tier; a part from a
/// state is said by its label.
/// Design: docs/design/types/fonts.md#a-font-says-its-parts
@MainActor
final class FontTests: XCTestCase {
    private static let members: [PropertyKey] = [
        FontElementContract.textRole.token, FontElementContract.fontFamily.token, FontElementContract.fontSize.token,
        FontElementContract.fontWeight.token, FontElementContract.fontAttributes.token,
    ]

    /// A member's own name, its tier's aside: `fontSize`.
    private static func part(_ key: PropertyKey) -> String {
        String(key.name.split(separator: ".").last ?? "")
    }

    /// The font members `node` says, by name.
    private func said(_ node: Node) -> [String: MemberValue] {
        Dictionary(uniqueKeysWithValues: Self.members.compactMap { key in node.properties[key].map { (Self.part(key), $0) } })
    }

    /// A FONT SAYS ONLY THE PARTS WRITTEN: a size is a size and nothing else, and every part written is its member.
    func testAFontSaysOnlyThePartsWritten() {
        XCTAssertEqual(said(Text("x").font(.size(13)).node), ["fontSize": .number(13)])
        XCTAssertEqual(said(Text("x").font(.weight(.semibold)).node), ["fontWeight": FontWeight.semibold.memberValue])
        XCTAssertEqual(said(Text("x").font(.attributes(.italic)).node), ["fontAttributes": FontAttributes.italic.memberValue])
        XCTAssertEqual(said(Text("x").font(.family("Inter").size(20).weight(.bold)).node), [
            "fontFamily": .name("Inter"), "fontSize": .number(20), "fontWeight": FontWeight.bold.memberValue,
        ])
        XCTAssertEqual(said(Text("x").font(.title.attributes([.italic, .monospacedDigits]).family(.monospaced)).node), [
            "textRole": TextRole.title.memberValue, "fontFamily": FontFamily.monospaced.memberValue,
            "fontAttributes": FontAttributes([.italic, .monospacedDigits]).memberValue,
        ])
    }

    /// THE STANDARD FONTS ARE THE RAMP'S STEPS AND THE PLATFORM'S TWO FAMILIES, each the part it names.
    func testTheStandardFontsNameOnePartEach() {
        for (font, role) in [
            (Font.display, TextRole.display), (.title, .title), (.headline, .headline), (.subtitle, .subtitle),
            (.body, .body), (.caption, .caption),
        ] {
            XCTAssertEqual(font, .role(role))
            XCTAssertEqual(said(Text("x").font(font).node), ["textRole": role.memberValue], "\(role)")
        }
        XCTAssertEqual(Font.system, .family(.system))
        XCTAssertEqual(Font.monospaced, .family(.monospaced))
        XCTAssertEqual(said(Text("x").font(.system).node), ["fontFamily": .enumeration(0)])
        XCTAssertEqual(said(Text("x").font(.monospaced).node), ["fontFamily": .enumeration(1)])
    }

    /// A PART SAID STANDS OVER THE SAME PART SAID BEFORE IT, and every other part said before stands.
    func testAPartSaidStandsOverTheSamePartSaidBefore() {
        let node = Text("x").font(.title.weight(.bold).family("Inter")).font(.size(20)).font(.system.weight(.medium)).node

        XCTAssertEqual(said(node), [
            "textRole": TextRole.title.memberValue, "fontFamily": .enumeration(0), "fontSize": .number(20),
            "fontWeight": FontWeight.medium.memberValue,
        ])
        XCTAssertEqual(Font.title.size(20).size(24), Font.title.size(24), "in the value too")
    }

    /// A FONT STANDS OVER A STYLE'S PART BY PART: the style's family and weight stand under an element's size, and
    /// the platform's family said stands over the style's.
    func testAFontStandsOverAStylesPartByPart() {
        let sheet = StyleSheet { Style<Text>().font(.family("Inter").weight(.semibold).size(14)) }

        let sized = Renders().render(Text("Hi").font(.size(20)).node, styles: sheet)
        XCTAssertEqual(sized.properties["fontSize"], .number(20), "the element's own")
        XCTAssertEqual(sized.properties["fontFamily"], .name("Inter"), "the style's family stands")
        XCTAssertEqual(sized.properties["fontWeight"], FontWeight.semibold.memberValue, "and its weight")

        let system = Renders().render(Text("Hi").font(.system).node, styles: sheet)
        XCTAssertEqual(system.properties["fontFamily"], .enumeration(0), "the platform's own, said over the style's")
        XCTAssertEqual(system.properties["fontSize"], .number(14))
    }

    /// A CONTROL STATE AND A SPAN SAY A FONT AS AN ELEMENT DOES: only the parts written.
    func testAControlStateAndASpanSayTheirFontsParts() {
        var button = Button("Save").font(.size(15)).controlState(.pressed) { $0.font(.weight(.bold)) }.node
        button.materialize()
        XCTAssertEqual(button.controlStates.first?.setters, ["fontWeight": FontWeight.bold.memberValue])

        let text = Renders().render(Text { TextSpan("let total").font(.monospaced.size(13)) }.font(.title).node)
        let span = text.subtree.first { $0.type == TextSpanContract.nodeType }
        func parts(_ patch: HostPatch) -> [String: MemberValue] {
            Dictionary(uniqueKeysWithValues: Self.members.compactMap { key in
                patch.properties[key].map { (Self.part(key), $0) }
            })
        }
        XCTAssertEqual(span.map(parts), ["fontFamily": .enumeration(1), "fontSize": .number(13)])
        XCTAssertEqual(parts(text), ["textRole": TextRole.title.memberValue])
    }

    /// A PART FROM A STATE IS SAID BY ITS LABEL and is the member's own tie - the size animated on the state's
    /// channel, the others set as they stand - with the parts said by value beside it.
    func testAPartFromAStateIsItsMembersTie() throws {
        let (size, weight) = (State(wrappedValue: 14.0), State(wrappedValue: FontWeight.regular))
        let (role, attributes) = (State(wrappedValue: TextRole.body), State(wrappedValue: FontAttributes.italic))
        func ties(_ node: Node) -> [String: String] {
            let patch = Differ().reconcile(nil, with: node).patch
            return Dictionary(uniqueKeysWithValues: (patch.driven?.attachments ?? [:]).map { (Self.part($0.key), "\($0.value.door)") })
        }

        let labeled = Text("x").font(.title.family(.monospaced))
            .font(size: size.projectedValue).font(weight: weight.projectedValue)
            .font(role: role.projectedValue).font(attributes: attributes.projectedValue).node
        XCTAssertEqual(ties(labeled), [
            "fontSize": "animated", "fontWeight": "plain", "textRole": "plain", "fontAttributes": "plain",
        ])
        XCTAssertEqual(labeled.properties[FontElementContract.fontFamily.token], .enumeration(1), "the family said by value stands")
    }

    /// A PART SAID AFTER THE SAME PART FROM A STATE STANDS IN ITS PLACE - the later wins, whichever road either took -
    /// a part not said leaves the state's tie, and a part from a state after one said is carried over it.
    func testAPartSaidLaterStandsOverThePartFromAState() {
        let size = State(wrappedValue: 14.0)
        let said = Text("x").font(size: size.projectedValue).font(.title.size(20)).node
        XCTAssertNil(said.driven[FontElementContract.fontSize.token], "the state's tie given up")
        XCTAssertEqual(said.properties[FontElementContract.fontSize.token], .number(20))

        let beside = Text("x").font(size: size.projectedValue).font(.weight(.bold)).node
        XCTAssertNotNil(beside.driven[FontElementContract.fontSize.token], "a part not said leaves the state's tie")

        let carried = Text("x").font(.size(20)).font(size: size.projectedValue).node
        XCTAssertNotNil(carried.driven[FontElementContract.fontSize.token], "a state after a value is carried")
    }

    /// EVERY ELEMENT WITH A FONT TAKES IT THROUGH `.font`: one of each element an application writes, given a font,
    /// says each of its parts in the tier's member - and together they are every element the library declares with
    /// the font tier.
    func testEveryElementWithAFontTakesItThroughFont() {
        let font = Font.title.family(.monospaced).size(13).weight(.semibold).attributes(.italic)
        let parts: [String: MemberValue] = [
            "textRole": TextRole.title.memberValue, "fontFamily": .enumeration(1), "fontSize": .number(13),
            "fontWeight": FontWeight.semibold.memberValue, "fontAttributes": FontAttributes.italic.memberValue,
        ]
        var written: Set<String> = []
        func takes<Element: FontElement>(_ element: Element, _ name: String) where Element.Modified: PropertyContainer {
            let node = element.font(font).node
            XCTAssertEqual(said(node), parts, name)
            written.insert(node.type.name)
        }
        let (on, words) = (State(wrappedValue: false), State(wrappedValue: "x"))
        takes(Text("x"), "Text")
        takes(TextSpan("x"), "TextSpan")
        takes(TextField(words.projectedValue), "TextField")
        takes(TextEditor(words.projectedValue), "TextEditor")
        takes(SearchField(words.projectedValue), "SearchField")
        takes(Button("x") {}, "Button")
        takes(Menu("x") { Button("y") {} }, "Menu")
        takes(Toggle("x", isOn: on.projectedValue), "Toggle")
        takes(Picker(["a", "b"], selection: words.projectedValue), "Picker")
        takes(DatePicker(CalendarDate(year: 2026, month: 12, day: 10)), "DatePicker")
        takes(TimePicker(ClockTime(hour: 9, minute: 30)), "TimePicker")
        takes(PlacedButton(Button("x") {}), "PlacedButton")
        takes(PlacedMenu(Menu("x") { Button("y") {} }), "PlacedMenu")
        takes(PlacedToggle(Toggle("x", isOn: on.projectedValue)), "PlacedToggle")
        takes(ToolbarButton("x"), "ToolbarButton")
        takes(ToolbarLabel(Text("x")), "ToolbarLabel")
        takes(ToolbarToggle("x", isOn: false), "ToolbarToggle")

        let wearing = LibraryContracts.elements
            .filter { $0.worn.contains { ObjectIdentifier($0) == ObjectIdentifier(FontElementContract.self) } }
            .map { $0.nodeType.name }
        XCTAssertEqual(written, Set(wearing), "every element the library declares with the font tier")

        let style = Style<Text>().font(font)
        XCTAssertEqual(said(style.node), parts, "a style's")
    }

    /// A FAMILY IS A NAME OR ONE OF THE PLATFORM'S OWN: written in quotes - a value in it where it has one - or
    /// after a dot, crossing as a name or as its number, read back as it was written, and hashing as it compares.
    func testAFamilyIsANameOrOneOfThePlatformsOwn() {
        let chosen = "Inter"
        XCTAssertEqual("\(chosen)" as FontFamily, "Inter")
        XCTAssertEqual(("Inter" as FontFamily).memberValue, .name("Inter"))
        for family in [FontFamily.system, .monospaced, "Inter"] {
            XCTAssertEqual(FontFamily(memberValue: family.memberValue), family, "\(family)")
        }
        XCTAssertNil(FontFamily(memberValue: .enumeration(2)), "no such family of the platform's")
        XCTAssertNil(FontFamily(memberValue: .string("Inter")), "words are no name")
        XCTAssertEqual([FontFamily.system, .monospaced, "Inter"].map(\.description), ["system", "monospaced", "Inter"])
        XCTAssertEqual(Set([Font.title, .title, .title.size(20), .monospaced]).count, 3, "a font hashes as it compares")
    }
}
