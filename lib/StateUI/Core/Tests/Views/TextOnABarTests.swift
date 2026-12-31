// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// A `Text` on a bar is the bar's label: its words - written, or its state's read as the bar is described - who it is,
/// and where it stands; nothing else written on it reaches the bar, and that is said.
@MainActor
final class TextOnABarTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    /// The groups a page's bar holds.
    private func bar(_ page: some View) -> [Node] {
        page.node.children.filter { $0.type == ToolbarGroupContract.nodeType }
    }

    /// Words on a bar stand alone as the bar's label, with who they are.
    func testATextOnABarIsItsLabel() throws {
        let groups = bar(Text("Page").toolbar(.bottom) { Text("3 items").id("count") })
        let label = try XCTUnwrap(groups.first?.children.first)

        XCTAssertEqual(label.type, ToolbarLabelContract.nodeType)
        XCTAssertEqual(label.properties[TextElementContract.text.token], .string("3 items"))
        XCTAssertEqual(label.identity, Text("x").id("count").node.identity, "who it is")
        XCTAssertEqual(groups.first?.properties[ToolbarGroupContract.standsAlone.token], .bool(true))
    }

    /// Its id and its place, said in either order, are one label standing in one place.
    func testItsIdAndPlaceInEitherOrderAreOneLabel() throws {
        let one = bar(Text("Page").toolbar { Text("Ready").id("status").placement(at: .start, order: 2) })
        let other = bar(Text("Page").toolbar { Text("Ready").placement(at: .start, order: 2).id("status") })

        for groups in [one, other] {
            let group = try XCTUnwrap(groups.first)
            XCTAssertEqual(group.properties[ToolbarGroupContract.position.token], ToolbarPosition.start.memberValue)
            XCTAssertEqual(group.properties[ToolbarGroupContract.order.token], .number(2))
            XCTAssertEqual(group.children.first?.identity, Text("x").id("status").node.identity)
        }
        XCTAssertEqual(one.first?.properties, other.first?.properties)
        XCTAssertEqual(one.first?.children.first?.properties, other.first?.children.first?.properties)
    }

    /// A label's picture stands before its words on the bar.
    func testALabelsPictureStandsBeforeItsWords() throws {
        let label = try XCTUnwrap(bar(Text("Page").toolbar { Label("Saved", icon: "saved.png") }).first?.children.first)
        XCTAssertEqual(label.properties[IconElementContract.icon.token], ("saved.png" as ImageSource).memberValue)
        XCTAssertEqual(label.properties[TextElementContract.text.token], .string("Saved"))
    }

    /// Words carried from a state are read as the bar is described - the label reads the state - and the label
    /// carries no state of its own.
    func testWordsFromAStateAreReadAsTheBarIsDescribed() throws {
        let caption = State(wrappedValue: "Draft")
        let label = try XCTUnwrap(bar(Text("Page").toolbar { Text(caption.projectedValue) }).first?.children.first)

        XCTAssertTrue(label.driven.isEmpty, "no state carried on the label")
        XCTAssertNil(label.properties[TextElementContract.text.token], "its words wait for the description")
        var described = label
        for read in label.describedReads { read.run(&described) }
        XCTAssertEqual(described.properties[TextElementContract.text.token], .string("Draft"))
        caption.wrappedValue = "Saved"
        described = label
        for read in label.describedReads { read.run(&described) }
        XCTAssertEqual(described.properties[TextElementContract.text.token], .string("Saved"), "the state as it stands")
    }

    /// The look a bar's words wear - their color and font, a background, padding - written on the words is the
    /// label's, the same before and after the words are given a place.
    func testTheLookWrittenOnTheWordsIsTheLabels() throws {
        let before = try XCTUnwrap(bar(Text("Page").toolbar {
            Text("Ready").textColor(.red).font(.weight(.bold)).background(Color.yellow).padding(4).placement(at: .start)
        }).first?.children.first)
        let after = try XCTUnwrap(bar(Text("Page").toolbar {
            Text("Ready").placement(at: .start).textColor(.red).font(.weight(.bold)).background(Color.yellow).padding(4)
        }).first?.children.first)

        XCTAssertEqual(before.properties, after.properties, "one look, either side of its place")
        XCTAssertEqual(Set(before.properties.keys.map(\.name)), [
            "TextElement.text", "TextColorElement.textColor", "FontElement.fontWeight",
            "BackgroundElement.background", "PaddingElement.padding",
        ])
    }

    /// What a bar's words cannot show - their lines, their spacing - is left out, and what was left out is said by
    /// name.
    func testWhatTheBarCannotShowIsLeftOutByName() throws {
        let label = try XCTUnwrap(bar(Text("Page").toolbar { Text("Ready").maximumLines(1).letterSpacing(2) })
            .first?.children.first)
        XCTAssertEqual(label.properties.keys.map(\.name), ["TextElement.text"])
        XCTAssertTrue(hasComplained(Text.leftOutOfABar(["letterSpacing", "maximumLines"])))
        XCTAssertTrue(hasComplained(
            "A Text on a bar shows its words and their look: letterSpacing, maximumLines written on it were left out"))
    }

    func testABarCarriesTheStyleKeyButLeavesOutALookFromAState() throws {
        let colored = try XCTUnwrap(bar(Text("Page").toolbar {
            Text("Ready").textColor(State(wrappedValue: Color.red).projectedValue)
        }).first?.children.first)
        let keyed = try XCTUnwrap(bar(Text("Page").toolbar { Text("Ready").style(StyleKey<Text>("quiet")) })
            .first?.children.first)

        XCTAssertNil(colored.properties[TextColorElementContract.textColor.token])
        XCTAssertTrue(colored.driven.isEmpty)
        XCTAssertTrue(hasComplained(Text.leftOutOfABar(["textColor"])))
        XCTAssertEqual(keyed.properties[StyledElementContract.style.token]?.name, "quiet")
    }

    /// A behavior a bar's words cannot honor - a handler, a handle - refuses the item: nothing stands on the bar or in
    /// its group, and what refused it is said by name.
    func testABehaviorTheBarCannotHonorRefusesTheItemByName() throws {
        let cases: [(Text, [String])] = [
            (Text("Ready").onTapped {}, ["tapped"]),
            (Text("Ready").control(Control<Text>()), ["control"]),
        ]
        for (text, names) in cases {
            XCTAssertTrue(bar(Text("Page").toolbar { text }).isEmpty, "\(names): no item")
            let group = bar(Text("Page").toolbar { ToolbarGroup { Button("Save"); text } }).first
            XCTAssertEqual(group?.children.map(\.type), [ToolbarButtonContract.nodeType], "\(names): none in a group")
            XCTAssertTrue(hasComplained(Text.refusedOnABar(names)), "\(names)")
        }
        XCTAssertTrue(hasComplained("A Text on a bar is words nobody acts on: written with tapped, it stands on no bar"))
    }

    /// The item is refused however it is written: given a place, in a list, or the only item of a group - which,
    /// holding nothing, stands on no bar either.
    func testARefusedItemStandsNowhereHoweverWritten() throws {
        XCTAssertTrue(bar(Text("Page").toolbar { Text("Ready").onTapped {}.placement(at: .start) }).isEmpty, "placed")
        let listed = bar(Text("Page").toolbar { [Text("Kept").id("kept"), Text("Tapped").onTapped {}] })
        XCTAssertEqual(listed.flatMap(\.children).map(\.identity), [Text("x").id("kept").node.identity], "listed")
        XCTAssertTrue(bar(Text("Page").toolbar { ToolbarGroup { Text("Ready").onTapped {} } }).isEmpty, "alone in a group")
    }

    /// What stands in a text's slots: a context menu, with no press to open it there, is left out by name; a sheet,
    /// never shown, refuses the item by its name; a layout member read from a state is left out by name.
    func testSlotsRefuseAndALayoutFromAStateIsLeftOut() throws {
        let shown = State(wrappedValue: false)
        XCTAssertFalse(bar(Text("Page").toolbar { Text("Ready").contextMenu { Button("Copy") } }).isEmpty)
        XCTAssertTrue(hasComplained(Text.leftOutOfABar(["contextMenu"])))
        XCTAssertFalse(bar(Text("Page").toolbar { Text("Ready").isEnabled(false) }).isEmpty, "words nobody acts on")
        XCTAssertTrue(hasComplained(Text.leftOutOfABar(["isEnabled"])))
        XCTAssertTrue(bar(Text("Page").toolbar { Text("Ready").sheet(isPresented: shown.projectedValue) { Text("S") } })
            .isEmpty)
        XCTAssertTrue(hasComplained(Text.refusedOnABar(["Sheet"])))

        let split = State(wrappedValue: GridLength.proportional(1))
        let label = try XCTUnwrap(bar(Text("Page").toolbar { Text("Ready").splitLength(split.projectedValue) })
            .first?.children.first)
        XCTAssertTrue(label.describedReads.isEmpty, "nothing read on the bar")
        XCTAssertTrue(hasComplained(Text.leftOutOfABar(["splitLength"])))
    }

    /// A style of the bar's words dresses words written as a `Text`, and what is written on the text stands over it.
    func testAStyleOfTheBarsWordsDressesATextAndItsOwnLookWins() throws {
        let sheet = StyleSheet { Style<Text>(.toolbarText).font(.weight(.bold)).textColor(.red) }
        let patch = Renders().render(Text("Page").toolbar { Text("Ready").textColor(.blue) }.node, styles: sheet)
        let label = try XCTUnwrap(patch.subtree.first { $0.type == ToolbarLabelContract.nodeType })
        XCTAssertEqual(label.properties[FontElementContract.fontWeight.token], FontWeight.bold.memberValue, "the style's")
        XCTAssertEqual(label.properties[TextColorElementContract.textColor.token], Color.blue.memberValue, "its own")
    }

    /// Being shown, given as a value, is honored: false places nothing, true places the words.
    func testBeingShownGivenAsAValueIsHonored() throws {
        XCTAssertTrue(bar(Text("Page").toolbar { Text("Ready").isVisible(false) }).isEmpty, "not shown")
        let shown = try XCTUnwrap(bar(Text("Page").toolbar { Text("Ready").isVisible(true) }).first?.children.first)
        XCTAssertEqual(shown.properties.keys.map(\.name), ["TextElement.text"], "shown, its words alone")
    }

    /// Words and who they are - written or from a state - are all a bar's text says, so nothing is said of them.
    func testWordsAndTheirIdAloneSayNothing() {
        let caption = State(wrappedValue: "Draft").projectedValue
        let words = TextElementContract.text.token
        for text in [Text("Ready"), Text("Ready").id("status"), Text(caption), Text(caption).id("status")] {
            let made = text.barWords(on: Node(contract: ToolbarLabelContract.self))
            XCTAssertEqual(made.leftOut, [], "\(text.node)")
            XCTAssertEqual(made.refusing, [], "\(text.node)")
            XCTAssertFalse(made.refused)
            XCTAssertEqual(made.made.properties.keys.filter { $0 != words }, [], "its words alone")
        }
    }

    /// A text whose frame is followed - labeled for a collector, or collecting its own - keeps off a bar: a bar's
    /// item reports no frame, as a view whose frame it changes on hears none there.
    func testATextWhoseFrameIsFollowedRefusesTheBar() {
        let labeled = Text("Ready").frameKey("status").barWords(on: Node(contract: ToolbarLabelContract.self))
        XCTAssertEqual(labeled.refusing, ["frameKey"])
        let collecting = Text("Ready").onFramesChanged(for: String.self) { _ in }
            .barWords(on: Node(contract: ToolbarLabelContract.self))
        XCTAssertEqual(collecting.refusing, ["onFramesChanged"])
    }

    /// Every member a `Text` can write is the label's, left out or refusing the item - one of the three - but being
    /// shown as a value, which is honored; and every field of a node is read.
    func testEveryMemberATextWritesHasOneFateOnABar() throws {
        for contract in TextContract.worn {
            for case let member as any PropertyMember in contract.members {
                let key = PropertyKey("\(contract.name).\(member.name)")
                var text = Text("Ready")
                text.node.properties[key] = .bool(true)
                let made = text.barWords(on: Node(contract: ToolbarLabelContract.self))
                let fates = [
                    made.made.properties[key] != nil, made.leftOut.contains(member.name),
                    made.refusing.contains(member.name),
                ].filter { $0 }.count
                let honored = key == VisualElementContract.isVisible.token || key == TextElementContract.text.token
                XCTAssertEqual(fates, honored ? (key == TextElementContract.text.token ? 1 : 0) : 1, "\(key.name)")
            }
        }
        let source = try SourceTree.text(in: "Projection.swift")
        // Where a bar's element stands is its maker's to say, as its type is.
        let whoItIs: Set<String> = ["type", "contract", "identity", "key", "isDeclaration", "branch", "barStanding"]
        for field in Set(Mirror(reflecting: Text("Ready").node).children.compactMap(\.label)).subtracting(whoItIs) {
            XCTAssertTrue(source.contains("node.\(field)"), "barWords does not read \(field)")
        }
    }

    /// Words made of spans, or none, give the bar no words: said, never silent.
    func testWordsOfSpansOrNoneAreSaid() throws {
        let spans = try XCTUnwrap(bar(Text("Page").toolbar { Text { TextSpan("Ready") } }).first?.children.first)
        let none = try XCTUnwrap(bar(Text("Page").toolbar { Text() }).first?.children.first)
        XCTAssertNil(spans.properties[TextElementContract.text.token])
        XCTAssertNil(none.properties[TextElementContract.text.token])
        XCTAssertTrue(hasComplained(Text.wordlessOnABar()))
    }

    /// Words from a state the bar cannot read as it is described show nothing there - no words written beneath
    /// them either, which would stand stale - and that is said.
    func testWordsOfAStateTheBarCannotReadAreSaid() throws {
        let words = TextElementContract.text.token
        var text = Text(State(wrappedValue: "Draft").projectedValue)
        text.node.driven[words]?.current = nil
        text.node.properties[words] = .string("Stale")
        let label = try XCTUnwrap(bar(Text("Page").toolbar { text }).first?.children.first)

        XCTAssertNil(label.properties[words], "no words beneath the state's")
        XCTAssertTrue(label.describedReads.isEmpty, "nothing read")
        XCTAssertTrue(hasComplained(Text.unreadOnABar()))
    }

    /// A style of `Text` styles a page's words, not a bar's label.
    func testAStyleOfTextReachesNoLabel() throws {
        let sheet = StyleSheet { Style<Text>().font(.size(30)) }
        let page = Text("Page").toolbar { Text("Ready").id("status") }
        let patch = Renders().render(page.node, styles: sheet)
        let label = try XCTUnwrap(patch.subtree.first { $0.type == ToolbarLabelContract.nodeType })
        XCTAssertNil(label.properties["fontSize"], "the bar's label wears no Text style")
        XCTAssertEqual(patch.properties["fontSize"], .number(30), "the page's words do")
    }

    /// Words in a group stand where the group does.
    func testWordsInAGroupStandWhereTheGroupDoes() throws {
        let groups = bar(Text("Page").toolbar {
            ToolbarGroup {
                Button("Save")
                Text("Saved 2 min ago")
            }
        })
        XCTAssertEqual(groups.first?.children.map(\.type), [ToolbarButtonContract.nodeType, ToolbarLabelContract.nodeType])
    }
}
