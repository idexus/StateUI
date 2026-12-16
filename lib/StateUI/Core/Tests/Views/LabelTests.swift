// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// Among views a `Label` is its picture before its words, in a row, both in its middle: the picture left to the words
/// for a screen reader, at its own size or in the square `iconSize` writes, 6 points from the words or as `iconSpacing`
/// says; the words wear their look, the row the rest.
@MainActor
final class LabelTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    /// The row a label is built as.
    private func row(_ label: Label) -> Node { label.node.built }

    func testALabelIsItsPictureBeforeItsWordsInARow() throws {
        let row = row(Label("Home", icon: .home))

        XCTAssertEqual(row.type, StackContract.nodeType)
        XCTAssertEqual(row.properties[StackContract.orientation.token], Orientation.horizontal.memberValue)
        XCTAssertEqual(row.properties[StackElementContract.spacing.token], .number(6), "6 points apart")
        XCTAssertEqual(row.children.map(\.type), [ImageContract.nodeType, TextContract.nodeType])
        let picture = row.children[0]
        XCTAssertEqual(picture.properties[ImageContract.source.token], ImageSource.home.memberValue)
        XCTAssertEqual(picture.properties[VisualElementContract.accessibilityPresence.token],
                       AccessibilityPresence.hidden.memberValue, "left to the words for a screen reader")
        XCTAssertNil(picture.properties[VisualElementContract.width.token], "at its own size")
        XCTAssertNil(picture.properties[VisualElementContract.height.token], "at its own size")
        XCTAssertEqual(row.children[1].properties[TextElementContract.text.token], .string("Home"))
    }

    /// The picture and the words stand in the middle of the row, however tall the row is made.
    func testItsPictureAndItsWordsStandInTheRowsMiddle() throws {
        let row = row(Label("Home", icon: .home))
        for child in row.children {
            XCTAssertEqual(child.properties[ViewContract.verticalAlignment.token], VerticalAlignment.center.memberValue,
                           "\(child.type)")
        }
    }

    func testItsPictureStandsInTheSquareWrittenAsFarFromItsWordsAsWritten() throws {
        let row = row(Label("Inbox", icon: "inbox.png").iconSize(20).iconSpacing(12))
        let picture = row.children[0]

        XCTAssertEqual(picture.properties[VisualElementContract.width.token], .number(20))
        XCTAssertEqual(picture.properties[VisualElementContract.height.token], .number(20))
        XCTAssertEqual(picture.properties[ContentModeElementContract.contentMode.token], ContentMode.fit.memberValue)
        XCTAssertEqual(row.properties[StackElementContract.spacing.token], .number(12))
    }

    /// A size and a gap from a state are handed to the picture and the row, which the host sets as they stand: the
    /// label reads neither.
    func testItsSizeAndGapFromAStateAreHandedOn() throws {
        let side = State(wrappedValue: 20.0), gap = State(wrappedValue: 6.0)
        let row = row(Label("Inbox", icon: "inbox.png").iconSize(side.projectedValue).iconSpacing(gap.projectedValue))

        XCTAssertNotNil(row.driven[StackElementContract.spacing.token], "the row's gap carried")
        XCTAssertNotNil(row.children[0].driven[VisualElementContract.width.token], "the picture's side carried")
        XCTAssertNotNil(row.children[0].driven[VisualElementContract.height.token], "the picture's side carried")
    }

    /// The words wear their look; a padding, a background and a border stand around the whole row.
    func testTheWordsWearTheirLookAndTheRowTheRest() throws {
        let row = row(Label("Home", icon: .home)
            .textColor(.red).font(.weight(.bold)).padding(4).background(Color.yellow).lineWidth(1))
        let (picture, words) = (row.children[0], row.children[1])

        XCTAssertEqual(words.properties[TextColorElementContract.textColor.token], Color.red.memberValue)
        XCTAssertEqual(words.properties[FontElementContract.fontWeight.token], FontWeight.bold.memberValue)
        XCTAssertNil(picture.properties[TextColorElementContract.textColor.token])
        XCTAssertNotNil(row.properties[PaddingElementContract.padding.token])
        XCTAssertNotNil(row.properties[BackgroundElementContract.background.token])
        XCTAssertEqual(row.properties[BorderElementContract.lineWidth.token], .number(1))
        XCTAssertNil(words.properties[PaddingElementContract.padding.token])
    }

    /// A font written on a label is its words': each part said by value, a part from a state handed on by its
    /// label, and none of it its picture's.
    func testAFontWrittenOnALabelIsItsWords() throws {
        let said = row(Label("Home", icon: .home).font(.title.weight(.semibold).family(.monospaced)))
        let (picture, words) = (said.children[0], said.children[1])
        XCTAssertEqual(words.properties[FontElementContract.textRole.token], TextRole.title.memberValue)
        XCTAssertEqual(words.properties[FontElementContract.fontWeight.token], FontWeight.semibold.memberValue)
        XCTAssertEqual(words.properties[FontElementContract.fontFamily.token], FontFamily.monospaced.memberValue)
        XCTAssertNil(words.properties[FontElementContract.fontSize.token], "a part not said")
        XCTAssertNil(picture.properties[FontElementContract.fontWeight.token])

        let (size, weight) = (State(wrappedValue: 14.0), State(wrappedValue: FontWeight.regular))
        let (role, attributes) = (State(wrappedValue: TextRole.body), State(wrappedValue: FontAttributes.italic))
        let carried = row(Label("Home", icon: .home)
            .font(size: size.projectedValue).font(weight: weight.projectedValue)
            .font(role: role.projectedValue).font(attributes: attributes.projectedValue))
        for member in [
            FontElementContract.fontSize.token, FontElementContract.fontWeight.token,
            FontElementContract.textRole.token, FontElementContract.fontAttributes.token,
        ] {
            XCTAssertNotNil(carried.children[1].driven[member], "\(member.name) carried to the words")
            XCTAssertNil(carried.children[0].driven[member], "\(member.name), not the picture's")
        }
    }

    /// A label written again with other words, another picture and another size is built again: each change reaches
    /// the host.
    func testALabelWrittenAnewIsBuiltAnew() throws {
        let renders = Renders()
        _ = renders.render(VStack { Label("Home", icon: .home) }.node)
        let patch = renders.render(VStack { Label("Away", icon: .star).iconSize(20).iconSpacing(4) }.node)
        let elements = patch.subtree

        let words = try XCTUnwrap(elements.first { $0.type == TextContract.nodeType })
        let picture = try XCTUnwrap(elements.first { $0.type == ImageContract.nodeType })
        let row = try XCTUnwrap(elements.first { $0.type == StackContract.nodeType && $0.properties[StackElementContract.spacing.token] != nil })
        XCTAssertEqual(words.properties[TextElementContract.text.token], .string("Away"))
        XCTAssertEqual(picture.properties[ImageContract.source.token], ImageSource.star.memberValue)
        XCTAssertEqual(picture.properties[VisualElementContract.width.token], .number(20))
        XCTAssertEqual(row.properties[StackElementContract.spacing.token], .number(4))
    }

    /// The color written for its words is its picture's too - an icon of the platform's drawn in it, as a button's -
    /// from a state as well, handed on; a label saying none leaves its picture the words' own.
    func testTheColorOfItsWordsIsItsPicturesToo() throws {
        let plain = row(Label("Home", icon: .home))
        XCTAssertNil(plain.children[0].properties[TintElementContract.tint.token], "the words' own")

        let colored = row(Label("Home", icon: .home).textColor(.orange))
        XCTAssertEqual(colored.children[0].properties[TintElementContract.tint.token], Color.orange.memberValue)
        XCTAssertEqual(colored.children[1].properties[TextColorElementContract.textColor.token], Color.orange.memberValue)

        let color = State(wrappedValue: Color.orange)
        let carried = row(Label("Home", icon: .home).textColor(color.projectedValue))
        XCTAssertNotNil(carried.children[0].driven[TintElementContract.tint.token], "the picture's tint carried")
        XCTAssertNotNil(carried.children[1].driven[TextColorElementContract.textColor.token], "the words' color carried")
    }

    /// On a bar the bar sizes its item: a size and a gap written on the label are left out there, by name.
    func testABarLeavesItsSizeAndGapOutByName() throws {
        let page = VStack { Text("Page") }.toolbar { Label("Saved", icon: "saved.png").iconSize(20).iconSpacing(4) }
        let label = try XCTUnwrap(page.node.children.first { $0.type == ToolbarGroupContract.nodeType }?.children.first)

        XCTAssertEqual(Set(label.properties.keys.map(\.name)), ["IconElement.icon", "TextElement.text"])
        XCTAssertTrue(hasComplained(Text.leftOutOfABar(["iconSize", "iconSpacing"], of: "Label")))
    }
}
