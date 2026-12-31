// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Observation
import XCTest
@_spi(Host) @testable import StateUI

/// A picker's values shown by labels: each value's words and picture cross in one order, and go wherever the picker does - into
/// a menu, onto a bar - with everything a picker of words alone promises.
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

    /// Each value crosses as its label's words and picture, its place found as a picker of words finds it.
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
        let words = Picker(Section.allCases, selection: section.projectedValue) { "\($0)" }
        XCTAssertNil(words.node.built.properties[icons], "words alone")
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

    /// The same for a value with no picture among pictured ones: its words follow their state, and nothing else is told.
    func testWordsOfAValueWithNoPictureFollowTheirState() throws {
        let (name, selected, built) = (State(wrappedValue: "Other"), State(wrappedValue: 1), Built())
        let renders = Renders()
        renders.render(VStack {
            built.count += 1
            return Picker([0, 1], selection: selected.projectedValue) {
                $0 == 0 ? Label("Home", icon: .home) : Label(name.projectedValue, icon: nil)
            }.id("p")
        }.node)
        Renderer.shared.clearInvalidation()
        name.wrappedValue = "Elsewhere"
        let picker = try XCTUnwrap(renders.revisit(changed: Renderer.shared.pendingChanges).subtree.first { $0.id == .named("p") })
        XCTAssertEqual(picker.properties[options], .strings(["Home", "Elsewhere"]))
        XCTAssertNil(picker.properties[icons])
        XCTAssertEqual(selected.wrappedValue, 1)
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

    /// A value with no picture says none, among labels: nothing stands in its picture's place, a side it says means nothing,
    /// and its words follow a state as another's do.
    func testAValueWithNoPictureSaysNone() {
        let (section, name) = (State(wrappedValue: Section.home), State(wrappedValue: "Anywhere"))
        let picker = Picker(Section.allCases, selection: section.projectedValue) { item in
            switch item {
            case .home: Label(name.projectedValue, icon: nil).iconSide(.top).iconSize(20).iconSpacing(2)
            case .search: Label("Search", icon: .search)
            case .favorites: Label("Favorites", icon: nil)
            }
        }
        let patch = Renders().render(picker.node)
        XCTAssertEqual(patch.properties[options], .strings(["Anywhere", "Search", "Favorites"]))
        XCTAssertEqual(patch.properties[icons], .values([.nothing, ImageSource.search.memberValue, .nothing]))
        XCTAssertNil(patch.properties[PickerContract.iconSides.token], "a side of no picture")
        XCTAssertFalse(hasComplained("A Picker's option is its words and its picture"), "nothing was asked that is not given")

        let plain = Picker(Section.allCases, selection: section.projectedValue) {
            Label("\($0)", icon: nil).textColor(.red)
        }.node.built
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

    /// Pictures that come and go cross with their values as they stand: moved with them, none sent once the last is gone, and the
    /// value held stays the value selected.
    func testPicturesComeAndGoWithTheirValues() {
        let (section, bare, order) = (
            State(wrappedValue: Section.search), State(wrappedValue: false), State(wrappedValue: Section.allCases))
        let renders = Renders()
        func patch() -> HostPatch {
            renders.render(Picker(order.wrappedValue, selection: section.projectedValue) { item in
                Label("\(item)", icon: bare.wrappedValue || item == .search ? nil : .star)
            }.node)
        }
        let star = ImageSource.star.memberValue
        XCTAssertEqual(patch().properties[icons], .values([star, .nothing, star]))

        order.wrappedValue = [.search, .favorites]
        let fewer = patch()
        XCTAssertEqual(fewer.properties[icons], .values([.nothing, star]))
        XCTAssertEqual(fewer.properties[selected], .number(0))

        bare.wrappedValue = true
        let none = patch()
        XCTAssertNil(none.properties[icons])
        XCTAssertTrue(none.clearedProperties.contains(icons), "the last one gone is told")
        XCTAssertNil(none.properties[options], "the words stand")
        XCTAssertEqual(section.wrappedValue, .search)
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

    /// On a bar a value with no picture, and nothing selected, leave the button with none: the picture before goes.
    func testABarsButtonLetsAPictureGo() throws {
        let section = State<Section?>(wrappedValue: .search)
        let renders = Renders()
        renders.render(VStack { Text("Page").toolbar {
            Picker(Section.allCases, selection: section.projectedValue) {
                Label("\($0)", icon: $0 == .search ? .search : nil)
            }
            .placeholder("Section").id("section")
        } }.node)
        for (value, words) in [(Section.home, "home"), (.search, "search"), (nil, "Section")] as [(Section?, String)] {
            Renderer.shared.clearInvalidation()
            section.wrappedValue = value
            let button = try XCTUnwrap(renders.revisit(changed: Renderer.shared.pendingChanges).subtree.first { $0.id == .named("section") })
            XCTAssertEqual(button.properties[.text], .string(words))
            XCTAssertEqual(button.properties[.icon], value == .search ? ImageSource.search.memberValue : nil)
            XCTAssertEqual(button.clearedProperties.contains(.icon), value != .search, words)
        }
    }

    /// Which of the two shows is the picker's to say, as a button's is.
    func testWhichOfWordsAndPictureShowsIsSaid() {
        let section = State(wrappedValue: Section.home)
        let node = Picker(Section.allCases, selection: section.projectedValue) { $0.label }.kind(.segmented).shows(.iconOnly).node.built
        XCTAssertEqual(node.properties[TextAndIconElementContract.shows.token], TextAndIconShown.iconOnly.memberValue)
    }

    /// A choice for a borrowed position that is gone lands nowhere, so nobody hears of a selection.
    func testAChoiceWhoseBorrowedPositionIsGoneRaisesNothing() throws {
        let values = State(wrappedValue: ["A"])
        let loan = values.projectedValue[0]
        var heard = 0
        let renders = Renders()
        let patch = renders.render(VStack {
            Picker(["A", "B"], selection: loan) {
                Label($0, icon: .star)
            }
            .onSelectionChanged { heard += 1 }
            .id("choice")
        }.node)
        let picker = try XCTUnwrap(patch.subtree.first {
            $0.id == .named("choice")
        })
        let event = try XCTUnwrap(picker.events?[.selectedIndexChanged])

        values.wrappedValue = []
        XCTAssertTrue(renders.fire(event, with: [.number(1)]))
        XCTAssertEqual(values.wrappedValue, [])
        XCTAssertEqual(heard, 0, "a choice written nowhere was announced")
    }

    /// A value chosen in a picker is a destination as one the application writes: what the state drives travels there.
    func testAChosenValueTravelsAsAWrittenOne() throws {
        let width = State(wrappedValue: 100.0)
        let renders = Renders()
        let patch = renders.render(VStack {
            Picker([100.0, 300], selection: width.projectedValue) { "\(Int($0))" }.id("choice")
            Rectangle().width(width.projectedValue)
        }.motionLaw(.spring(), for: width.projectedValue).node)
        let picker = try XCTUnwrap(patch.subtree.first { $0.id == .named("choice") })

        XCTAssertTrue(renders.fire(try XCTUnwrap(picker.events?[.selectedIndexChanged]), with: [.number(1)]))

        let lanes = try XCTUnwrap(width.storage.channelLanes)
        XCTAssertEqual(lanes.destination, 300)
        XCTAssertEqual(lanes.value, 100, "the width jumped, its law passed over")
    }

    /// A value chosen through a conversion is a destination too: what its source drives travels there.
    func testAValueChosenThroughAConversionTravelsToo() throws {
        let width = State(wrappedValue: 100.0)
        let steps = width.projectedValue.convert { Int($0) } back: { Double($0) }
        let renders = Renders()
        let patch = renders.render(VStack {
            Picker([100, 300], selection: steps) { "\($0)" }.id("choice")
            Rectangle().width(width.projectedValue)
        }.motionLaw(.spring(), for: width.projectedValue).node)
        let picker = try XCTUnwrap(patch.subtree.first { $0.id == .named("choice") })

        XCTAssertTrue(renders.fire(try XCTUnwrap(picker.events?[.selectedIndexChanged]), with: [.number(1)]))

        let lanes = try XCTUnwrap(width.storage.channelLanes)
        XCTAssertEqual(lanes.destination, 300)
        XCTAssertEqual(lanes.value, 100, "the width jumped, its law passed over")
    }

    /// A way back takes a choice as the user's: into the one property of a model, and where the round trip is not exact.
    func testAWayBackTakesAChoiceAsTheUsers() throws {
        let track = State(wrappedValue: Track())
        let held = State(wrappedValue: 1.0)
        let selections = [
            track.projectedValue.speed.convert { Int($0) } back: { Double($0) },
            held.projectedValue.convert { Int($0) } back: { Double(min($0, 2)) },
        ]
        for selection in selections {
            var heard = 0
            let renders = Renders()
            let patch = renders.render(VStack {
                Picker([1, 2, 3], selection: selection) { "\($0)" }.onSelectionChanged { heard += 1 }.id("choice")
            }.node)
            let picker = try XCTUnwrap(patch.subtree.first { $0.id == .named("choice") })
            XCTAssertTrue(renders.fire(try XCTUnwrap(picker.events?[.selectedIndexChanged]), with: [.number(2)]))
            XCTAssertEqual(heard, 1, "the choice landed")
        }
        XCTAssertEqual(track.wrappedValue.speed, 3, "through the model's setter")
        XCTAssertEqual(held.wrappedValue, 2, "at what the way back makes of it")
    }

    /// A choice made on the player shown before the owner took another edits neither: the picker still shows the first one's
    /// speed. Once the new player is shown, a choice is its.
    func testAChoiceBeforeTheReplacementPlayerIsShownEditsNeither() throws {
        let first = Track()
        let second = Track()
        let owner = State(wrappedValue: first)
        var heard = 0
        let renders = Renders()
        let patch = renders.render(VStack {
            Picker([1.0, 2.0], selection: owner.projectedValue.speed)
                .onSelectionChanged { heard += 1 }
                .id("speed")
        }.node)
        let picker = try XCTUnwrap(patch.subtree.first {
            $0.id == .named("speed")
        })
        let event = try XCTUnwrap(picker.events?[.selectedIndexChanged])

        Renderer.shared.clearInvalidation()
        owner.wrappedValue = second
        XCTAssertTrue(renders.fire(event, with: [.number(1)]))

        XCTAssertEqual(first.speed, 1)
        XCTAssertEqual(second.speed, 1,
                       "the choice made on the first player edited its replacement")
        XCTAssertEqual(heard, 0)

        renders.revisit(changed: Renderer.shared.pendingChanges)
        XCTAssertTrue(renders.fire(event, with: [.number(1)]))
        XCTAssertEqual(second.speed, 2)
        XCTAssertEqual(heard, 1)
    }

    /// The same through a conversion, whose way back leads into the player.
    func testAConvertedChoiceBeforeTheReplacementPlayerIsShownEditsNeither() throws {
        let (first, second) = (Track(), Track())
        let owner = State(wrappedValue: first)
        let renders = Renders()
        let patch = renders.render(VStack {
            Picker([1, 2], selection: owner.projectedValue.speed.convert { Int($0) } back: { Double($0) }).id("speed")
        }.node)
        let event = try XCTUnwrap(patch.subtree.first { $0.id == .named("speed") }?.events?[.selectedIndexChanged])

        Renderer.shared.clearInvalidation()
        owner.wrappedValue = second
        XCTAssertTrue(renders.fire(event, with: [.number(1)]))
        XCTAssertEqual([first.speed, second.speed], [1, 1], "the choice made on the first player edited its replacement")

        renders.revisit(changed: Renderer.shared.pendingChanges)
        XCTAssertTrue(renders.fire(event, with: [.number(1)]))
        XCTAssertEqual([first.speed, second.speed], [1, 2])
    }

    /// A picker of a property of a model that says nothing of its changes writes it, and nobody is told that it does not.
    func testAPickerOfAPlainModelsPropertyWritesItInSilence() throws {
        let foot = State(wrappedValue: Foot())
        let said = SaidOnce.shared.everySaid.count
        let renders = Renders()
        let patch = renders.render(VStack {
            Picker([38, 40], selection: foot.projectedValue.size) { "\($0)" }.id("size")
        }.node)
        let event = try XCTUnwrap(patch.subtree.first { $0.id == .named("size") }?.events?[.selectedIndexChanged])

        XCTAssertTrue(renders.fire(event, with: [.number(1)]))
        XCTAssertEqual(foot.wrappedValue.size, 40)
        XCTAssertEqual(SaidOnce.shared.everySaid.dropFirst(said).filter { $0.contains("size") }, [])
    }
}

/// A model that says nothing of its changes.
@MainActor
private final class Foot {
    var size = 38
}

/// A model of somebody else's.
@MainActor @Observable
private final class Track {
    var speed = 1.0
}
