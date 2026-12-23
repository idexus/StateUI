// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// A picker's values shown by labels: each value's words and picture cross in one order, and go wherever the picker does - into
/// a menu, onto a bar - with everything a picker of captions promises.
@MainActor
final class PickerLabelTests: XCTestCase {
    /// A value saying itself how it shows.
    private enum Section: CaseIterable {
        case home, search, favorites

        @MainActor var label: Label {
            switch self {
            case .home: Label("Home", icon: .home)
            case .search: Label("Search", icon: .search)
            case .favorites: Label("Favorites", icon: "heart.png")
            }
        }
    }

    private let options = ChoiceElementContract.options.token
    private let icons = ChoiceElementContract.icons.token
    private let selected = ChoiceElementContract.selectedIndex.token

    private var pictures: MemberValue { [ImageSource?.some(.home), .search, "heart.png"].memberValue }

    /// The same as a host is told them, each in the theme in force.
    private let shown = MemberValue.values([ImageSource.home.memberValue, ImageSource.search.memberValue, .string("heart.png")])

    /// Each value crosses as its label's words and picture, its place found as a picker of captions finds it.
    func testAValueShowsByItsLabelsWordsAndPicture() {
        let section = State(wrappedValue: Section.search)
        let written = Picker(Section.allCases, selection: section.projectedValue) { item in
            switch item {
            case .home: Label("Home", icon: .home)
            case .search: Label("Search", icon: .search)
            case .favorites: Label("Favorites", icon: "heart.png")
            }
        }
        for picker in [written, Picker(Section.allCases, selection: section.projectedValue) { $0.label }] {
            let node = picker.kind(.tabBar).node.built
            XCTAssertEqual(node.properties[options], .strings(["Home", "Search", "Favorites"]))
            XCTAssertEqual(node.properties[icons], pictures)
            XCTAssertEqual(node.properties[selected], .number(1))
            XCTAssertEqual(node.properties[PickerContract.kind.token], PickerKind.tabBar.memberValue)
        }
        let captions = Picker(Section.allCases, selection: section.projectedValue) { "\($0)" }
        XCTAssertNil(captions.node.built.properties[icons], "captions are words alone")
    }

    /// Nothing selected is nothing selected, and a choice comes back as its value.
    func testAPickerOfLabelsHoldsNoValueAndTakesOne() {
        let section = State<Section?>(wrappedValue: nil)
        let renders = Renders()
        let patch = renders.render(Picker(Section.allCases, selection: section.projectedValue) { $0.label }.node)
        XCTAssertEqual(patch.properties[selected], .number(-1))
        XCTAssertTrue(renders.fire(patch.events?[.selectedIndexChanged] ?? -1, with: [.number(2)]))
        XCTAssertEqual(section.wrappedValue, .favorites)
    }

    /// A label's words from a state are the picker's to read: a write of it describes the picker again, never the body.
    func testALabelsWordsFromAStateAreReadAsThePickerIsDescribed() {
        let (section, name, built) = (State(wrappedValue: Section.home), State(wrappedValue: "Home"), Built())
        let renders = Renders()
        func patch(_ changed: Set<ObjectIdentifier>? = nil) -> HostPatch {
            changed.map { renders.revisit(changed: $0) } ?? renders.render(VStack {
                built.count += 1
                return Picker(Section.allCases, selection: section.projectedValue) { item in
                    item == .home ? Label(name.projectedValue, icon: .home) : item.label
                }.id("picker")
            }.node)
        }
        XCTAssertEqual(patch().subtree.first { $0.id == .named("picker") }?.properties[options], .strings(["Home", "Search", "Favorites"]))

        Renderer.shared.clearInvalidation()
        name.wrappedValue = "Start"
        let again = patch(Renderer.shared.pendingChanges).subtree.first { $0.id == .named("picker") }
        XCTAssertEqual(again?.properties[options], .strings(["Start", "Search", "Favorites"]))
        XCTAssertEqual(built.count, 1, "the body writing it is no reader")
    }

    private final class Built { var count = 0 }

    /// A picker takes a label's words and picture: what else is written on one is left out by name.
    func testWhatElseIsWrittenOnAnOptionsLabelIsLeftOut() {
        let section = State(wrappedValue: Section.home)
        let node = Picker([Section.home], selection: section.projectedValue) {
            $0.label.font(.size(20)).iconSize(30).opacity(0.5)
        }.node.built
        XCTAssertEqual(node.properties[options], .strings(["Home"]))
        XCTAssertTrue(hasComplained("A Picker's option is its words and its picture"))
        XCTAssertTrue(hasComplained("iconSize"))
        XCTAssertTrue(hasComplained("opacity"))
        XCTAssertTrue(hasComplained("fontSize"))
    }

    /// A value with no picture says a Text, among labels: nothing stands in its picture's place, and its words follow a state
    /// as a label's do.
    func testAValueWithNoPictureSaysAText() {
        let (section, name) = (State(wrappedValue: Section.home), State(wrappedValue: "Anywhere"))
        let picker = Picker(Section.allCases, selection: section.projectedValue) { item in
            switch item {
            case .home: Text(name.projectedValue)
            case .search: Label("Search", icon: .search)
            case .favorites: Text("Favorites")
            }
        }
        let patch = Renders().render(picker.node)
        XCTAssertEqual(patch.properties[options], .strings(["Anywhere", "Search", "Favorites"]))
        XCTAssertEqual(patch.properties[icons], .values([.nothing, ImageSource.search.memberValue, .nothing]))

        let plain = Picker(Section.allCases, selection: section.projectedValue) { Text("\($0)").textColor(.red) }.node.built
        XCTAssertEqual(plain.properties[options], .strings(["home", "search", "favorites"]))
        XCTAssertNil(plain.properties[icons], "none has a picture, so none is said")
        XCTAssertTrue(hasComplained("textColor"))
    }

    /// The side a label says its picture stands on crosses with it, in the values' order; none does while every label leaves it
    /// to the platform, and one from a state describes the picker again and not the body.
    func testTheSideALabelSaysItsPictureStandsOnCrosses() {
        let (section, side, built) = (State(wrappedValue: Section.home), State(wrappedValue: IconSide.automatic), Built())
        let sides = PickerContract.iconSides.token
        let plain = Picker(Section.allCases, selection: section.projectedValue) { $0.label.iconSide(.automatic) }.node.built
        XCTAssertNil(plain.properties[sides])
        let one = Picker(Section.allCases, selection: section.projectedValue) { $0 == .search ? $0.label.iconSide(.top) : $0.label }
        XCTAssertEqual(one.node.built.properties[sides], [IconSide.automatic, .top, .automatic].memberValue)

        let renders = Renders()
        _ = renders.render(VStack {
            built.count += 1
            return Picker(Section.allCases, selection: section.projectedValue) { $0.label.iconSide(side.projectedValue) }.id("picker")
        }.node)
        Renderer.shared.clearInvalidation()
        side.wrappedValue = .end
        let again = renders.revisit(changed: Renderer.shared.pendingChanges).subtree.first { $0.id == .named("picker") }
        XCTAssertEqual(again?.properties[sides], [IconSide.end, .end, .end].memberValue)
        XCTAssertEqual(built.count, 1, "the body writing it is no reader")
    }

    /// Runs are no words an option can be named by.
    func testAnOptionOfRunsIsSaidToHaveNoWords() {
        let section = State(wrappedValue: Section.home)
        let node = Picker([Section.home], selection: section.projectedValue) { _ in Text { TextSpan("Ho"); TextSpan("me") } }.node.built
        XCTAssertEqual(node.properties[options], .strings([""]))
        XCTAssertTrue(hasComplained("A Picker's option with no words of its own"))
    }

    /// In a menu its rows have their pictures; on a bar its button has the selected value's, following the selection.
    func testItsPicturesGoIntoAMenuAndOntoABar() throws {
        let section = State(wrappedValue: Section.search)
        let picker = { Picker(Section.allCases, selection: section.projectedValue) { $0.label }.id("section") }
        let menu = Renders().render(VStack { Menu("View") { picker() } }.node)
        let group = try XCTUnwrap(menu.subtree.first { $0.type == MenuPickerContract.nodeType })
        XCTAssertEqual(group.properties[options], .strings(["Home", "Search", "Favorites"]))
        XCTAssertEqual(group.properties[icons], shown)

        let renders = Renders()
        let bar = renders.render(VStack { Text("Page").toolbar { picker() } }.node)
        let item = try XCTUnwrap(bar.subtree.first { $0.id == .named("section") })
        XCTAssertEqual(item.type, ToolbarButtonContract.nodeType)
        XCTAssertEqual(item.properties[.text], .string("Search"))
        XCTAssertEqual(item.properties[.icon], ImageSource.search.memberValue)
        XCTAssertEqual(item.subtree.first { $0.type == MenuPickerContract.nodeType }?.properties[icons], shown)

        Renderer.shared.clearInvalidation()
        section.wrappedValue = .favorites
        let moved = renders.revisit(changed: Renderer.shared.pendingChanges).subtree.first { $0.id == .named("section") }
        XCTAssertEqual(moved?.properties[.text], .string("Favorites"))
        XCTAssertEqual(moved?.properties[.icon], .string("heart.png"))
    }

    /// Which of the two shows is the picker's to say, as a button's is.
    func testWhichOfWordsAndPictureShowsIsSaid() {
        let section = State(wrappedValue: Section.home)
        let node = Picker(Section.allCases, selection: section.projectedValue) { $0.label }.kind(.segmented).shows(.iconOnly).node.built
        XCTAssertEqual(node.properties[TextAndIconElementContract.shows.token], TextAndIconShown.iconOnly.memberValue)
    }
}
