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

    /// A square a model says for a picture it has not is nobody's: nought, or no number, builds the same words.
    func testNoPictureHasNoSquareToSayWrong() {
        let plain = row(Label("Other", icon: nil))
        for square in [0, -3, Double.nan, .infinity] {
            let label = row(Label("Other", icon: nil).iconSize(square).iconSide(.top).iconSpacing(40))
            XCTAssertEqual(label.properties, plain.properties, "\(square)")
            XCTAssertEqual(label.children.map(\.type), [.text], "\(square)")
            let button = Button(action: {}) { Label("Other", icon: nil).iconSize(square) }.node
            XCTAssertNil(button.properties[IconPlacementElementContract.iconSize.token], "\(square)")
        }
    }

    /// Geometry from states, of a picture that is not there, is read by nobody: turning it asks for no render.
    func testGeometryOfNoPictureHasNoReader() {
        let (side, size, gap) = (State(wrappedValue: IconSide.start), State(wrappedValue: 20.0), State(wrappedValue: 4.0))
        let renders = Renders()
        renders.render(VStack {
            Label("Home", icon: nil).iconSide(side.projectedValue).iconSize(size.projectedValue).iconSpacing(gap.projectedValue)
        }.node)
        Renderer.shared.clearInvalidation()
        for value in IconSide.allCases where value != .start {
            side.wrappedValue = value
            size.wrappedValue += 10
            gap.wrappedValue += 4
            XCTAssertFalse(Renderer.shared.needsRender, "\(value): geometry of no picture became a reader")
        }
    }

    /// A label with no picture is its words alone: none is made for it and no gap kept, whatever side, square or gap is said
    /// of the picture it has not, each by value or from a state; the words keep their look and the row what is written on it.
    func testALabelWithNoPictureIsItsWordsAlone() throws {
        let (side, size, gap) = (State(wrappedValue: IconSide.top), State(wrappedValue: 20.0), State(wrappedValue: 9.0))
        let plain = row(Label("Home", icon: nil).textColor(.red).padding(4))
        XCTAssertEqual(plain.children.map(\.type), [.text])
        XCTAssertEqual(plain.properties[StackContract.orientation.token], Orientation.horizontal.memberValue)
        XCTAssertEqual(plain.children[0].properties[TextColorElementContract.textColor.token], Color.red.memberValue)
        XCTAssertNotNil(plain.properties[PaddingElementContract.padding.token])

        for said in IconSide.allCases {
            let label = row(Label("Home", icon: nil).iconSide(said).iconSize(20).iconSpacing(9).textColor(.red).padding(4))
            XCTAssertEqual(label.properties, plain.properties, "\(said)")
            XCTAssertEqual(label.children.map(\.type), [.text], "\(said)")
            XCTAssertEqual(label.children[0].properties, plain.children[0].properties, "\(said)")
        }
        let stated = row(Label("Home", icon: nil)
            .iconSide(side.projectedValue).iconSize(size.projectedValue).iconSpacing(gap.projectedValue))
        XCTAssertTrue(stated.driven.isEmpty)
        XCTAssertEqual(stated.children.map(\.type), [.text])
    }

    /// A picture that goes and comes again leaves the words who they are, and stands where it is said to once it is back.
    func testAPictureGoesAndComesBackWhereItIsSaid() {
        let (icon, renders) = (State<ImageSource?>(wrappedValue: .home), Renders())
        func parts() -> [NodeType] {
            renders.render(VStack { Label("Home", icon: icon.wrappedValue).iconSide(.end) }.node)
            return renders.elements.filter { [.image, .text].contains($0.type) }.map(\.type)
        }
        func words() -> ElementID? { renders.elements.first { $0.type == .text }?.id }
        XCTAssertEqual(parts(), [.text, .image])
        let first = words()
        icon.wrappedValue = nil
        XCTAssertEqual(parts(), [.text])
        XCTAssertEqual(words(), first)
        icon.wrappedValue = .star
        XCTAssertEqual(parts(), [.text, .image])
        XCTAssertEqual(words(), first)
    }

    /// Its picture stands on the side written - over its words or under them the two stand one under another, each in the
    /// other's middle - and `.automatic` is before them, as where nothing is written.
    func testItsPictureStandsOnTheSideWritten() throws {
        let sides: [(IconSide, Orientation, [NodeType])] = [
            (.automatic, .horizontal, [.image, .text]), (.start, .horizontal, [.image, .text]),
            (.end, .horizontal, [.text, .image]), (.top, .vertical, [.image, .text]), (.bottom, .vertical, [.text, .image]),
        ]
        XCTAssertEqual(Set(sides.map(\.0)), Set(IconSide.allCases))
        for (side, orientation, order) in sides {
            let both = row(Label("Home", icon: .home).iconSide(side).iconSpacing(4))
            XCTAssertEqual(both.properties[StackContract.orientation.token], orientation.memberValue, "\(side)")
            XCTAssertEqual(both.children.map(\.type), order, "\(side)")
            XCTAssertEqual(both.properties[StackElementContract.spacing.token], .number(4), "\(side)")
            let alignment = orientation == .vertical
                ? (ViewContract.horizontalAlignment.token, HorizontalAlignment.center.memberValue)
                : (ViewContract.verticalAlignment.token, VerticalAlignment.center.memberValue)
            for child in both.children { XCTAssertEqual(child.properties[alignment.0], alignment.1, "\(side): \(child.type)") }
        }
    }

    /// A side from a state turns with it: the label is described again, the body writing it is not, and neither its picture
    /// nor its words is made again.
    func testASideFromAStateTurnsWithIt() throws {
        final class Built { var times = 0 }
        let (side, built, renders) = (State(wrappedValue: IconSide.start), Built(), Renders())
        renders.render(VStack {
            built.times += 1
            return Label("Home", icon: .home).iconSide(side.projectedValue)
        }.node)
        let parts = { renders.elements.filter { [.image, .text].contains($0.type) } }
        let made = parts().map(\.id)
        XCTAssertEqual(parts().map(\.type), [.image, .text])

        Renderer.shared.clearInvalidation()
        side.wrappedValue = .bottom
        let patch = renders.revisit(changed: Renderer.shared.pendingChanges).subtree
        XCTAssertEqual(patch.compactMap { $0.properties[StackContract.orientation.token] }, [Orientation.vertical.memberValue])
        XCTAssertEqual(built.times, 1, "the body hands the side on and reads it not")
        XCTAssertEqual(parts().map(\.type), [.text, .image])
        XCTAssertEqual(parts().map(\.id), made.reversed(), "the picture and the words stay themselves")
        XCTAssertTrue(patch.allSatisfy {
            !$0.replace && $0.properties[ImageContract.source.token] == nil && $0.properties[TextElementContract.text.token] == nil
        }, "neither is written again")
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

    /// A bar stands its items' pictures itself: a side is left out there, by name, and `.automatic` asks for nothing.
    func testABarLeavesItsSideOutByName() throws {
        func label(_ side: IconSide) throws -> Node {
            let page = VStack { Text("Page") }.toolbar { Label("Saved", icon: "saved.png").iconSide(side) }
            return try XCTUnwrap(page.node.children.first { $0.type == ToolbarGroupContract.nodeType }?.children.first)
        }
        for side in [IconSide.automatic, .top] {
            XCTAssertEqual(Set(try label(side).properties.keys.map(\.name)), ["IconElement.icon", "TextElement.text"], "\(side)")
            XCTAssertEqual(hasComplained(Text.leftOutOfABar(["iconSide"], of: "Label")), side == .top, "\(side)")
        }
    }

    /// On a bar the bar sizes its item: a size and a gap written on the label are left out there, by name.
    func testABarLeavesItsSizeAndGapOutByName() throws {
        let page = VStack { Text("Page") }.toolbar { Label("Saved", icon: "saved.png").iconSize(20).iconSpacing(4) }
        let label = try XCTUnwrap(page.node.children.first { $0.type == ToolbarGroupContract.nodeType }?.children.first)

        XCTAssertEqual(Set(label.properties.keys.map(\.name)), ["IconElement.icon", "TextElement.text"])
        XCTAssertTrue(hasComplained(Text.leftOutOfABar(["iconSize", "iconSpacing"], of: "Label")))
    }

    func testALabelClaimsNoApplicationIdentity() {
        let renders = Renders()
        renders.render(VStack {
            Label("Home", icon: .home).iconSide(.bottom)
            Text("Draft").id("words")
            Image(.star).id("picture")
        }
        .identityScope(keeping: ["words", "picture"])
        .node)

        XCTAssertEqual(renders.words(), ["Home", "Draft"],
                       "the label claimed the application's words")
        XCTAssertEqual(renders.elements.filter { $0.type == .image }.count, 2,
                       "the label claimed the application's picture")
    }
}
