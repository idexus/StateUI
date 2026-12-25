// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// An identity a class instance gives: its description is its type's name, whatever instance it is.
private final class Ticket: Hashable {
    let number: Int

    init(_ number: Int) { self.number = number }

    static func == (one: Ticket, other: Ticket) -> Bool { one.number == other.number }

    func hash(into hasher: inout Hasher) { hasher.combine(number) }
}

/// A menu entry's identity a class instance gives: its description is its type's name, whatever instance it is.
private final class MenuChoice: Hashable {
    let number: Int

    init(_ number: Int) { self.number = number }

    static func == (one: MenuChoice, other: MenuChoice) -> Bool { one.number == other.number }

    func hash(into hasher: inout Hasher) { hasher.combine(number) }
}

/// An identity whose description differs at every asking - an address, a clock - and whose value does not.
private struct Restless: Hashable, CustomStringConvertible {
    let number: Int

    nonisolated(unsafe) static var asked = 0

    var description: String {
        Self.asked += 1
        return "restless \(Self.asked)"
    }
}

/// A view holding a state and a conversion of it, so a render walks it and converts.
private struct Converting: View {
    @State private var level = 0.5

    var body: some View {
        Slider($level.convert { $0 * 2 })
    }
}

/// An application whose one window shows a view named as its scene is.
private struct OneNamedApplication: Application {
    var body: some Scene { WindowGroup { Text("One").id("1") } }
}

/// Who a view is: the value an identity was written from, compared as that value, and its name in the patch.
@MainActor
final class IdentityTests: XCTestCase {
    func testReservingAnIdentityKeepsTheParentsPlacementRules() {
        let path = State(wrappedValue: [Int]())
        let view = ZStack {
            NavigationStack(path.projectedValue) { Text("Root") } destination: { Text("\($0)") }
                .id("navigation")
        }
        .identityScope(keeping: ["navigation"])
        let patch = Renders().render(view.nodes[0])
        XCTAssertFalse(patch.subtree.contains { $0.type == .navigationStack })
        XCTAssertTrue(hasComplained("was left out of ZStack"))
    }

    /// A RENDER THAT MAKES NO ELEMENT SPELLS NO IDENTITY: walk paths, builder paths, conversion sites, layout slots,
    /// routes and authors' identities are worked as numbers and values; a text is made only as an element is born.
    func testARenderThatMakesNoElementSpellsNoIdentity() {
        let renders = Renders()
        let path = State(wrappedValue: [1, 2])
        let shown = true
        func tree() -> Node {
            NavigationStack(path.projectedValue) {
                VStack {
                    if shown { Text("then") } else { Text("else") }
                    ForEach([Ticket(1), Ticket(2)]) { ticket in Text("\(ticket.number)") }
                    Layout(["a", "b"], parameters: State(wrappedValue: 0.0).projectedValue) { Text($0) } placements: { _, _ in [] }
                    Converting()
                    Text("marked").id(Restless(number: 1))
                }
            } destination: { (level: Int) in
                Text("level \(level)")
            }.node
        }
        renders.render(tree())
        let texts = Renderer.shared.texts

        renders.render(tree())

        XCTAssertEqual(Renderer.shared.texts, texts, "a second render, no element born: no text")
    }

    /// An identity is matched as its value; a changing description is never needed to allocate or retain its key.
    func testAnIdentityWhoseDescriptionChangesKeepsItsElement() {
        let renders = Renders()
        func list() -> Node {
            VStack { ForEach([Restless(number: 1), Restless(number: 2)]) { Text("\($0.number)") } }.node
        }

        let asked = Restless.asked
        let first = renders.render(list()).children.map(\.id)
        let second = renders.render(list())

        XCTAssertNil(second.arrangement, "the same elements, in the same order")
        XCTAssertEqual(Restless.asked, asked, "descriptions are diagnostics, not runtime keys")
        XCTAssertEqual(first.count, 2)
    }

    /// Two siblings written with one identity are told apart by a variant - and that is said: the second never keeps
    /// the first's state.
    func testTwoSiblingsWithOneIdentityAreSaid() {
        let renders = Renders()

        renders.render(VStack {
            ForEach([7, 7]) { number in Text("\(number)") }
        }.node)

        XCTAssertTrue(hasComplained("share the identity \"7\""))
    }

    /// Two different identities that describe themselves alike - a class prints its type's name - are two elements,
    /// each following its own value through a new order, and nothing is said: an identity is matched as its value.
    func testTwoIdentitiesDescribedAlikeAreTwoElements() {
        let renders = Renders()
        func list(_ tickets: [Ticket]) -> Node {
            VStack { ForEach(tickets) { ticket in Text("\(ticket.number)") } }.node
        }
        let (one, two) = (Ticket(1), Ticket(2))

        let first = renders.render(list([one, two])).children.map(\.id)
        let second = renders.render(list([two, one])).arrangement

        XCTAssertNotEqual(first[0], first[1], "two elements")
        XCTAssertEqual(second, [first[1], first[0]], "each followed its own ticket")
        XCTAssertFalse(hasComplained("Ticket"), "nothing to say")
    }

    /// One name under two parents is two elements - an id is distinct among siblings, no further - each keyed by
    /// the name, and each handle names its own by where it stands: the keys from the root down, apart at the parents;
    /// both keep their places through a render, and nothing is said.
    func testAHandleNamesItsViewByWhereItStands() throws {
        let renders = Renders()
        let left = Control<TextField>(), right = Control<TextField>()
        func page() -> Node {
            HStack {
                VStack { TextField("left").id("editor").control(left) }
                VStack { TextField("right").id("editor").control(right) }
            }.node
        }

        let fields = renders.render(page()).subtree.filter { $0.type == .textField }.map(\.id)
        XCTAssertEqual(fields, [.named("editor"), .named("editor")], "each keyed by its name")
        let (one, other) = (try XCTUnwrap(left.places.first), try XCTUnwrap(right.places.first))
        XCTAssertEqual(one.last, .named("editor"))
        XCTAssertEqual(other.last, .named("editor"))
        XCTAssertEqual(one.count, 3, "the stack, the column, the field")
        XCTAssertNotEqual(one, other, "apart at the columns")
        XCTAssertEqual(one.dropLast(2), other.dropLast(2), "under one stack")
        XCTAssertNil(renders.render(page()).arrangement, "the same elements again, in the same order")
        XCTAssertEqual(left.places, [one], "kept")
        XCTAssertEqual(right.places, [other], "kept")
        XCTAssertFalse(hasComplained("editor"), "nothing to say: the ids are distinct among their siblings")
    }

    /// A scene's name is StateUI's, a window's too, apart from the views': a view named `1` beside the scene `1`
    /// keeps its name, and the scene its own.
    func testAViewNamedAsASceneKeepsItsName() throws {
        Renderer.shared.setApplication(OneNamedApplication())
        defer { OpenScenes.shared.reset() }
        HostBoundary.connectWindow()

        let tree = Renders().render(OpenScenes.shared.tree(of: try XCTUnwrap(Renderer.shared.madeApplication())))

        XCTAssertEqual(tree.children.first?.id, .scene("1"), "the scene, behind its own separator")
        XCTAssertTrue(tree.subtree.contains { $0.type == .text && $0.id == .named("1") }, "the view named 1 too")
    }

    /// A marker written with an id stays itself when another is put before it: matched by its id, not by its place
    /// among the map's markers.
    func testAMarkerKeepsItsElementByItsId() {
        let renders = Renders()
        func map(_ names: [String]) -> Node {
            Map().markers { names.map { MapMarker($0, at: MapLocation(latitude: 52,
                longitude: 21)).id($0) } }.node
        }

        let first = renders.render(map(["A", "B"])).children.map(\.id)
        let second = renders.render(map(["C", "A", "B"])).children.map(\.id)

        XCTAssertEqual(Array(second.dropFirst()), first, "A and B kept their elements")
        XCTAssertFalse(first.contains(second[0]), "C is a new one")
    }

    /// A menu entry's id is told by its value, as every other identity is: two that describe themselves alike are
    /// two entries, and nothing is said.
    func testAMenuEntrysIdIsItsValue() {
        let renders = Renders()

        let entries = renders.render(Text("Row").contextMenu {
            Button("One").id(MenuChoice(1))
            Button("Two").id(MenuChoice(2))
        }.node).subtree.filter { $0.type == .menuItem }.map(\.id)

        XCTAssertEqual(Set(entries).count, 2, "two entries")
        XCTAssertFalse(hasComplained("MenuChoice"), "nothing to say")
    }

    /// Distinct identities that describe themselves apart say nothing.
    func testDistinctIdentitiesSayNothing() {
        let renders = Renders()

        renders.render(VStack {
            ForEach(["identityA", "identityB"]) { name in Text(name) }
        }.node)

        XCTAssertFalse(hasComplained("\"identityA\""))
    }

    /// Unequal IDs with the same hash keep their own live handlers through insertion and reordering.
    func testAHashCollisionDoesNotExchangeHandlers() throws {
        let renders = Renders()
        var heard: [Int] = []
        func tree(_ numbers: [Int]) -> Node {
            VStack {
                ForEach(numbers.map { Collision(number: $0) }) { key in
                    Button("\(key.number)") { heard.append(key.number) }
                }
            }.node
        }
        let first = renders.render(tree([7, 9]))
        let seven = try XCTUnwrap(first.children.first)
        let nine = try XCTUnwrap(first.children.last)
        XCTAssertNotEqual(seven.id, nine.id)
        let moved = renders.render(tree([9, 11, 7]))
        XCTAssertEqual(moved.arrangement?.first, nine.id)
        XCTAssertEqual(moved.arrangement?.last, seven.id)
        XCTAssertTrue(renders.fire(try XCTUnwrap(nine.events?[.clicked])))
        XCTAssertTrue(renders.fire(try XCTUnwrap(seven.events?[.clicked])))
        XCTAssertEqual(heard, [9, 7])
    }

    /// Hand-written slots keep their positions among one another when the builder inserts both named and unnamed siblings.
    func testPositionalChildrenIgnoreBuilderAndNamedSiblings() throws {
        let renders = Renders()
        func tree(expanded: Bool) -> Node {
            var node = VStack {
                if expanded {
                    Text("conditional")
                    Text("extra").id("named")
                }
                Text("stable")
            }.node
            node.children.append(Text("first slot").node)
            node.children.append(Text("second slot").node)
            return node
        }
        let first = renders.render(tree(expanded: false))
        let ids = try XCTUnwrap(first.arrangement)
        guard ids.count == 3 else { return XCTFail("Expected the builder child and two positional slots") }
        let expanded = try XCTUnwrap(renders.render(tree(expanded: true)).arrangement)
        XCTAssertEqual(Array(expanded.dropFirst()), [.named("named"), ids[0], ids[1], ids[2]])
        XCTAssertEqual(renders.render(tree(expanded: false)).arrangement, ids)
    }

    /// Hand-written slots keep their positions among one another when named siblings are put in or taken out by hand
    /// before them - a stack's pages before what the stack declares: position counts the anonymous alone.
    func testPositionalChildrenIgnoreNamedSiblingsPutInByHand() throws {
        let renders = Renders()
        func tree(pages: [String]) -> Node {
            var node = VStack { Text("root") }.node
            node.children.append(contentsOf: pages.map { Text($0).id($0).node })
            node.children.append(Text("first slot").node)
            node.children.append(Text("second slot").node)
            return node
        }
        let first = try XCTUnwrap(renders.render(tree(pages: ["one"])).arrangement)
        guard first.count == 4 else { return XCTFail("Expected the root, a named page and two positional slots") }
        let slots = Array(first.suffix(2))

        let pushed = try XCTUnwrap(renders.render(tree(pages: ["one", "two"])).arrangement)
        XCTAssertEqual(Array(pushed.suffix(2)), slots, "a named sibling put in before them")
        let popped = try XCTUnwrap(renders.render(tree(pages: [])).arrangement)
        XCTAssertEqual(Array(popped.suffix(2)), slots, "named siblings taken out before them")
    }

    /// A change of transition identity updates the presentation of a named control while its handler stays live.
    func testChangingTheTransitionIdentityKeepsTheControlHandler() throws {
        let renders = Renders()
        var heard: [String] = []
        func tree(_ name: String) -> Node {
            VStack { Button("Open") { heard.append(name) }.id("button").transitionID(name) }.node
        }
        let first = try XCTUnwrap(renders.render(tree("thumbnail")).child("button"))
        let handler = try XCTUnwrap(first.events?[.clicked])
        let oldTransition = try XCTUnwrap(first.properties[.transitionID])
        let next = try XCTUnwrap(renders.render(tree("card")).child("button"))
        XCTAssertNotEqual(try XCTUnwrap(next.properties[.transitionID]), oldTransition)
        XCTAssertFalse(next.replace)
        XCTAssertTrue(renders.fire(handler))
        XCTAssertEqual(heard, ["card"])
    }

    /// Reusing a sibling's name and handle after removal never routes a late event from its previous life to the new
    /// control.
    func testANamedControlCanRegainItsHandleWithoutRegainingItsHandler() throws {
        let renders = Renders()
        let handle = Control<Button>()
        var heard: [Int] = []
        func tree(_ generation: Int?) -> Node {
            VStack {
                if let generation {
                    Button("Go") { heard.append(generation) }.id("action").control(handle)
                }
            }.node
        }
        let first = try XCTUnwrap(renders.render(tree(1)).child("action")?.events?[.clicked])
        let place = try XCTUnwrap(handle.places.first)
        XCTAssertEqual(renders.render(tree(nil)).arrangement, [])
        XCTAssertTrue(handle.places.isEmpty, "its view gone, the handle is on none")
        XCTAssertFalse(renders.fire(first))
        let next = try XCTUnwrap(renders.render(tree(2)).child("action")?.events?[.clicked])
        XCTAssertEqual(handle.places, [place])
        XCTAssertFalse(renders.fire(first))
        XCTAssertTrue(renders.fire(next))
        XCTAssertEqual(heard, [2])
    }

    /// A TAB SET ASIDE KEEPS NOTHING OF ANOTHER ONE CLOSED.
    func testAParkedTabReleasesAnotherTabsClosedIdentity() {
        let renders = Renders()
        let first = Ticket(1)
        var second: Ticket? = Ticket(2)
        let third = Ticket(3)
        weak let released = second

        func tree(_ shown: Ticket, keeping keys: [Ticket]) -> Node {
            VStack {
                Text("Document \(shown.number)").id(shown)
            }
            .identityScope(keeping: keys).node
        }

        renders.render(tree(first, keeping: [first, second!, third]))
        renders.render(tree(second!, keeping: [first, second!, third]))
        renders.render(tree(third, keeping: [first, second!, third]))
        second = nil

        renders.render(tree(third, keeping: [first, third]))
        renders.render(tree(third, keeping: [first, third]))

        XCTAssertNil(released,
                     "the parked first tab still owns the closed second tab")
        XCTAssertEqual(renders.words().sorted(),
                       ["Document 1", "Document 3"])
        withExtendedLifetime(renders) {}
    }
}

private struct Collision: Hashable {
    let number: Int
    func hash(into hasher: inout Hasher) { hasher.combine(0) }
}
