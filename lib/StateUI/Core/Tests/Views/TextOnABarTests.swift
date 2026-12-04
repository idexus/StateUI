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

    /// A picture given to the words stands before them on the bar.
    func testAPictureStandsBeforeTheWords() throws {
        let label = try XCTUnwrap(bar(Text("Page").toolbar { Text("Saved").icon("saved.png") }).first?.children.first)
        XCTAssertEqual(label.properties[IconElementContract.icon.token], ImageSource("saved.png").memberValue)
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

    /// What else is written on the words - a look, a style, lines, selection, a gesture's handler - reaches no bar,
    /// and that is said; a label is made of its words alone.
    func testWhatElseIsWrittenOnTheWordsReachesNoBar() throws {
        let written: [Text] = [
            Text("Ready").fontSize(20),
            Text("Ready").maximumLines(1),
            Text("Ready").maximumLines(State(wrappedValue: 1).projectedValue),
            Text("Ready").isSelectable(true),
            Text("Ready").onTapped {},
            Text("Ready").style(StyleKey<Text>("status")),
        ]
        for text in written {
            let label = try XCTUnwrap(bar(Text("Page").toolbar { text }).first?.children.first)
            XCTAssertEqual(label.properties.keys.map(\.name), ["TextElement.text"], "\(text.node.properties.keys)")
            XCTAssertTrue(label.events.isEmpty, "no handler on the bar")
            XCTAssertFalse(text.node.saysOnlyWhoItIs(beside: [TextElementContract.text.token]), "said of \(text)")
        }
        XCTAssertTrue(hasComplained(Text.leftOutOfABar))
    }

    /// Words and who they are - written or from a state - are all a bar's text says, so nothing is said of them.
    func testWordsAndTheirIdAloneSayNothing() {
        let caption = State(wrappedValue: "Draft").projectedValue
        let words = TextElementContract.text.token
        for text in [Text("Ready"), Text("Ready").id("status"), Text(caption), Text(caption).id("status")] {
            XCTAssertTrue(text.node.saysOnlyWhoItIs(beside: [words]), "\(text.node)")
        }
    }

    /// Words given runs too show the runs on a page; a bar shows the words and leaves the runs out, which is said.
    func testRunsWrittenBesideWordsAreLeftOut() throws {
        let text = Text("Ready").spans { TextSpan("Re").fontWeight(.bold); TextSpan("ady") }
        let label = try XCTUnwrap(bar(Text("Page").toolbar { text }).first?.children.first)
        XCTAssertEqual(label.properties[TextElementContract.text.token], .string("Ready"))
        XCTAssertTrue(label.children.isEmpty, "no runs on the bar")
        XCTAssertFalse(text.node.saysOnlyWhoItIs(beside: [TextElementContract.text.token]))
    }

    /// Words made of spans, or none, give the bar no words: said, never silent.
    func testWordsOfSpansOrNoneAreSaid() throws {
        let spans = try XCTUnwrap(bar(Text("Page").toolbar { Text().spans { TextSpan("Ready") } }).first?.children.first)
        let none = try XCTUnwrap(bar(Text("Page").toolbar { Text() }).first?.children.first)
        XCTAssertNil(spans.properties[TextElementContract.text.token])
        XCTAssertNil(none.properties[TextElementContract.text.token])
        XCTAssertTrue(hasComplained(Text.wordlessOnABar))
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
        XCTAssertTrue(hasComplained(Text.unreadOnABar))
    }

    /// A style of `Text` styles a page's words, not a bar's label.
    func testAStyleOfTextReachesNoLabel() throws {
        let sheet = StyleSheet { Style<Text>().fontSize(30) }
        let page = Text("Page").toolbar { Text("Ready").id("status") }
        let patch = Renders().render(page.node, styles: sheet)
        let label = try XCTUnwrap(patch.subtree.first { $0.type == ToolbarLabelContract.nodeType })
        XCTAssertNil(label.properties["fontSize"], "the bar's label wears no Text style")
        XCTAssertEqual(patch.properties["fontSize"], .number(30), "the page's words do")
    }

    /// Words in a group stand where the group does.
    func testWordsInAGroupStandWhereTheGroupDoes() throws {
        let groups = bar(Text("Page").toolbar {
            ControlGroup {
                ToolbarButton("Save")
                Text("Saved 2 min ago")
            }
        })
        XCTAssertEqual(groups.first?.children.map(\.type), [ToolbarButtonContract.nodeType, ToolbarLabelContract.nodeType])
    }
}
