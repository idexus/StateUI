// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// A `Picker` written in a menu is one group of its options standing in that menu - no submenu, no heading: the hosts
/// are handed a `MenuPicker` holding the options, the selected one and a version of the values behind them, raised
/// as the values move whatever their captions say; a choice lands on the selection once, before its handlers.
@MainActor
final class PickerInAMenuTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    private struct Document: Equatable {
        let number: Int
        let title: String
    }

    /// The group a row's context menu holds, as a patch - a sparse one's too.
    private func group(_ patch: HostPatch) throws -> HostPatch {
        try XCTUnwrap(patch.subtree.first { $0.type == MenuPickerContract.nodeType })
    }

    func testAPickerInAMenuIsOneGroupOfItsOptions() throws {
        let size = State(wrappedValue: "M")
        let renders = Renders()
        let patch = renders.render(Text("Row").contextMenu {
            Button("Open") {}
            Picker(["S", "M", "L"], selection: size.projectedValue).id("size")
        }.node)
        let menu = try XCTUnwrap(patch.children.first { $0.type == ContextMenuContract.nodeType })
        XCTAssertEqual(menu.children.map(\.type), [MenuItemContract.nodeType, MenuPickerContract.nodeType])
        let picker = try group(patch)
        XCTAssertEqual(picker.properties[ChoiceElementContract.options.token], .strings(["S", "M", "L"]))
        XCTAssertEqual(picker.properties[ChoiceElementContract.selectedIndex.token], 1.memberValue)
        XCTAssertEqual(picker.children.count, 0, "its options are no children: the hosts make its rows")
    }

    /// UI-06: each value has a number of its own while it is offered, wherever it stands and whatever its caption says - `[A, B]`
    /// to `[B, A]` swaps two numbers under one name - and one that came takes a number none had, one that went before included.
    func testAValueKeepsItsNumberWhereverItStands() throws {
        let (a, b, c) = (Document(number: 1, title: "Document"), Document(number: 2, title: "Document"),
                         Document(number: 3, title: "Document"))
        let order = State(wrappedValue: [a, b])
        let chosen = State<Document?>(wrappedValue: nil)
        let renders = Renders()
        func numbers() throws -> [Int]? {
            let patch = renders.render(Text("Row").contextMenu {
                Picker(order.wrappedValue, selection: chosen.projectedValue) { $0.title }.id("docs")
            }.node)
            return patch.subtree.first { $0.type == MenuPickerContract.nodeType }?.properties[.optionNumbers]
                .flatMap([Int].init(memberValue:))
        }
        func offers(_ documents: [Document]) throws -> [Int]? {
            order.wrappedValue = documents
            return try numbers()
        }
        XCTAssertEqual(try numbers(), [0, 1])
        XCTAssertNil(try numbers(), "values that stand say nothing again")

        XCTAssertEqual(try offers([b, a]), [1, 0])
        XCTAssertEqual(try offers([c, b, a]), [2, 1, 0], "one came before them")
        XCTAssertEqual(try offers([b, a]), [1, 0])
        XCTAssertEqual(try offers([b, c, a]), [1, 3, 0], "the number of the one that went is nobody's")
        XCTAssertEqual(try offers([a, a]), [4, 0], "a value offered twice is two rows")
        XCTAssertEqual(try offers([]), [])
        XCTAssertEqual(try offers([a]), [5])
    }

    /// A choice lands on the selection first, then its handler reads it there - once.
    func testAChoiceLandsOnTheSelectionBeforeItsHandler() throws {
        let size = State(wrappedValue: "M")
        var heard: [String] = []
        let renders = Renders()
        let picker = try group(renders.render(Text("Row").contextMenu {
            Picker(["S", "M", "L"], selection: size.projectedValue)
                .onSelectionChanged { heard.append(size.wrappedValue) }
                .id("size")
        }.node))
        let event = try XCTUnwrap(picker.events?[ChoiceElementContract.selectedIndexChanged.token])
        XCTAssertTrue(renders.fire(event, with: [2.memberValue]))
        XCTAssertEqual(size.wrappedValue, "L")
        XCTAssertEqual(heard, ["L"])
    }

    /// A row of the value already selected - the same row, or an equal value's at another place - says nothing.
    func testARowOfTheSelectedValueSaysNothing() throws {
        let letter = State(wrappedValue: "A")
        var heard: [String] = []
        let renders = Renders()
        let picker = try group(renders.render(Text("Row").contextMenu {
            Picker(["A", "B", "A"], selection: letter.projectedValue)
                .onSelectionChanged { heard.append(letter.wrappedValue) }
                .id("letters")
        }.node))
        let event = try XCTUnwrap(picker.events?[ChoiceElementContract.selectedIndexChanged.token])
        renders.fire(event, with: [2.memberValue])
        XCTAssertEqual(heard, [], "an equal value at another row selects nothing new")
    }

    /// No value selected, or none to choose from, selects no row and writes nothing.
    func testNoneSelectedMarksNoRow() throws {
        let chosen = State<String?>(wrappedValue: nil)
        let renders = Renders()
        let picker = try group(renders.render(Text("Row").contextMenu {
            Picker(["S", "M"], selection: chosen.projectedValue)
        }.node))
        XCTAssertEqual(picker.properties[ChoiceElementContract.selectedIndex.token], (-1).memberValue)
        XCTAssertNil(chosen.wrappedValue)
    }

    /// A menu and a bar stand a picture their own way: the side a label says, by value or from a state, is a page's, and one
    /// picker written for all three is told nothing of it.
    func testAMenuAndABarStandThePictureTheirOwnWay() throws {
        let (size, side) = (State(wrappedValue: "M"), State(wrappedValue: IconSide.top))
        func picker(_ label: @escaping (Label) -> Label) -> Picker {
            Picker(["S", "M"], selection: size.projectedValue) { label(Label($0, icon: .star)) }
        }
        for picker in [picker { $0.iconSide(.top) }, picker { $0.iconSide(side.projectedValue) }] {
            let menu = try group(Renders().render(Text("Row").contextMenu { picker }.node))
            XCTAssertNil(menu.properties[PickerContract.iconSides.token])
            XCTAssertEqual(menu.properties[ChoiceElementContract.options.token], .strings(["S", "M"]))
            XCTAssertFalse(hasComplained(Picker.leftOutOfAMenu(["iconSides"])))

            let bar = try group(Renders().render(VStack { Text("Page") }.toolbar { picker }.node))
            XCTAssertNil(bar.properties[PickerContract.iconSides.token])
            XCTAssertFalse(hasComplained(Picker.leftOutOfABar(["iconSides"])))
        }
    }
}
