// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
import XCTest

/// A `Picker` written on a bar: the bar's button saying the selected value's words, opening its options as one group,
/// the selected one checked; a choice there writes the selection, and the words follow it.
@MainActor
final class PickerOnABarTests: XCTestCase {
    private let selected = ChoiceElementContract.selectedIndex.token
    private let chosen = ChoiceElementContract.selectedIndexChanged.token

    private func bar(_ picker: Picker) -> some View {
        VStack { Text("Page").toolbar(.top) { picker.id("size") } }
    }

    private func item(in patch: HostPatch) throws -> HostPatch {
        try XCTUnwrap(patch.subtree.first { $0.id == .named("size") })
    }

    private func group(in item: HostPatch) throws -> HostPatch {
        try XCTUnwrap(item.subtree.first { $0.type == MenuPickerContract.nodeType })
    }

    /// On a bar a picker is the bar's button saying the selected value's words; its menu is the picker's options as
    /// one group, the selected one checked.
    func testAPickerOnABarIsAButtonSayingItsSelection() throws {
        let size = State(wrappedValue: "M")
        let patch = Renders().render(bar(Picker(["S", "M", "L"], selection: size.projectedValue)).node)
        let item = try item(in: patch)
        XCTAssertEqual(item.type, ToolbarButtonContract.nodeType)
        XCTAssertEqual(item.properties[.text], .string("M"))
        let group = try group(in: item)
        XCTAssertEqual(group.properties[ChoiceElementContract.options.token], ["S", "M", "L"].memberValue)
        XCTAssertEqual(group.properties[selected], .number(1))
        XCTAssertNil(group.id == .named("size") ? group : nil, "the button is who the picker is, not its group")
    }

    /// In a bar's group a picker is the same button, its options in its menu.
    func testAPickerInABarsGroupIsTheSameButton() throws {
        let size = State(wrappedValue: "S")
        let patch = Renders().render(VStack {
            Text("Page").toolbar(.top) { ToolbarGroup { Picker(["S", "M"], selection: size.projectedValue).id("size") } }
        }.node)
        let item = try item(in: patch)
        XCTAssertEqual(item.type, ToolbarButtonContract.nodeType)
        XCTAssertEqual(item.properties[.text], .string("S"))
        XCTAssertEqual(try group(in: item).properties[selected], .number(0))
    }

    /// The button's words follow the selection: a choice in its menu, and the program's write.
    func testTheButtonsWordsFollowTheSelection() throws {
        let size = State(wrappedValue: "M")
        let renders = Renders()
        let item = try item(in: renders.render(bar(Picker(["S", "M", "L"], selection: size.projectedValue)).node))
        let group = try group(in: item)

        XCTAssertTrue(renders.fire(group.events?[chosen] ?? -1, with: [.number(2)]))
        XCTAssertEqual(size.wrappedValue, "L", "the choice written")
        var again = renders.revisit(changed: Renderer.shared.pendingChanges)
        XCTAssertEqual(again.subtree.first { $0.id == .named("size") }?.properties[.text], .string("L"), "the choice's words")

        size.wrappedValue = "S"
        again = renders.revisit(changed: Renderer.shared.pendingChanges)
        XCTAssertEqual(again.subtree.first { $0.id == .named("size") }?.properties[.text], .string("S"), "the program's")
    }

    /// With nothing selected the button says the picker's placeholder, else its name for assistive technology; with
    /// neither it says nothing, which is said.
    func testWithNothingSelectedItSaysItsPlaceholder() throws {
        let none = State<String?>(wrappedValue: nil)
        let placed = try item(in: Renders().render(
            bar(Picker(["S", "M"], selection: none.projectedValue).placeholder("Size")).node))
        XCTAssertEqual(placed.properties[.text], .string("Size"))
        let named = try item(in: Renders().render(
            bar(Picker(["S", "M"], selection: none.projectedValue).accessibilityLabel("Size")).node))
        XCTAssertEqual(named.properties[.text], .string("Size"))

        let bare = try item(in: Renders().render(bar(Picker(["S", "M"], selection: none.projectedValue)).node))
        XCTAssertEqual(bare.properties[.text], .string(""))
        XCTAssertTrue(hasComplained(Picker.namelessOnABar), "said once")
    }

    /// Options that no longer hold the selected value leave the button saying the placeholder.
    func testChangedOptionsChangeItsWords() throws {
        let options = State(wrappedValue: ["S", "M", "L"])
        let size = State(wrappedValue: "L")
        let renders = Renders()
        let tree = { self.bar(Picker(options.wrappedValue, selection: size.projectedValue).placeholder("Size")).node }
        XCTAssertEqual(try item(in: renders.render(tree())).properties[.text], .string("L"))
        options.wrappedValue = ["S", "M"]
        XCTAssertEqual(try item(in: renders.settled(tree(), changed: Renderer.shared.pendingChanges)).properties[.text],
                       .string("Size"))
    }

    /// A form or a look a bar's button does not wear is left out by name and the picker stands; what would never
    /// happen there - its list's opening heard - keeps it off the bar, which is said.
    func testWhatABarCannotDoIsLeftOutOrKeepsItOff() throws {
        let size = State(wrappedValue: "M")
        let segmented = Renders().render(bar(Picker(["S", "M"], selection: size.projectedValue).kind(.segmented)).node)
        XCTAssertEqual(try item(in: segmented).type, ToolbarButtonContract.nodeType, "it stands, its form left out")

        let heard = Renders().render(bar(Picker(["S", "M"], selection: size.projectedValue).onOpened {}).node)
        XCTAssertNil(heard.subtree.first { $0.id == .named("size") }, "an opening never heard keeps it off")
    }

    /// A picker with nothing chosen says on a bar the placeholder it was given, and where it has none what assistive
    /// technologies call it, each written or said by a state, which it follows.
    func testAnEmptySelectionReadsItsBoundWordsOnABar() throws {
        let choice = State<String?>(wrappedValue: nil)
        let prompt = State(wrappedValue: "Choose a size")
        let renders = Renders()
        let picker = Picker(["S", "M"], selection: choice.projectedValue) {
            Label($0, icon: .star)
        }
        .placeholder(prompt.projectedValue)

        let first = try item(in: renders.render(bar(picker).node))
        XCTAssertEqual(first.properties[.text], .string("Choose a size"),
                       "the bound placeholder was discarded")

        Renderer.shared.clearInvalidation()
        prompt.wrappedValue = "Choose a different size"
        let next = renders.revisit(changed: Renderer.shared.pendingChanges)
        XCTAssertEqual(try item(in: next).properties[.text],
                       .string("Choose a different size"))

        let named = Picker(["S", "M"], selection: choice.projectedValue)
            .accessibilityLabel(prompt.projectedValue)
        XCTAssertEqual(try item(in: Renders().render(bar(named).node))
            .properties[.text], .string("Choose a different size"))
    }
}
