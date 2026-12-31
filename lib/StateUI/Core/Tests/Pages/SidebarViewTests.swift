// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// The flyout, as Swift describes it.
//
// A SidebarView puts two pages in the patch - the pane and the page under it,
// each wearing the identity of its half - and whether the pane is showing as
// one property. Coming back there is one report, and it says what is true now.

import XCTest
@_spi(Host) @testable import StateUI

/// The pane. A page like any other, which is the whole point - and its view
/// names it, so the pane arrives with a title.
private struct MenuPage: View {
    @Binding var section: String
    @Binding var menu: Bool

    var body: some View {
        VStack {
            Button("Today") {
                section = "today"
                menu = false
            }
            Button("Archive") {
                section = "archive"
                menu = false
            }
        }
        .pageTitle("Sections")
    }
}

/// The page under the pane, named for the section it shows - again whenever it
/// is handed another.
private struct DetailPage: View {
    let section: String

    var body: some View {
        AnyView(node: label(section))
            .pageTitle(section)
    }
}

/// The flyout under test, over whatever state is lent to it.
@MainActor
private func flyout(
    _ menu: Binding<Bool>,
    _ section: Binding<String>
) -> SidebarView {
    SidebarView {
        MenuPage(section: section, menu: menu)
    } detail: {
        DetailPage(section: section.wrappedValue)
    }
    .showsSidebar(menu)
}

@MainActor
final class SidebarViewTests: XCTestCase {
    // MARK: - What goes out

    /// Two children, each wearing the identity of its half - so a patch about
    /// one of them can never be taken for the other.
    func testTheTwoHalvesAreTheChildren() {
        let menu = State<Bool>(false)
        let section = State<String>("today")

        let patch = Renders().settled(flyout(menu.projectedValue, section.projectedValue).node)

        XCTAssertEqual(patch.type, "SidebarView")
        XCTAssertEqual(patch.children.map { $0.id }, [.named("sidebar"), .named("detail")])
        XCTAssertEqual(patch.children.map { $0.properties["PageElement.title"] },
                       [.string("Sections"), .string("today")])
    }

    /// A ground said of its pages stands over the sidebar view's own whichever road either took, as a later
    /// modifier's does on one view: words said over its own state leave no channel; a state said over its own words is
    /// the channel.
    func testAGroundSaidOfItsPagesStandsOverItsOwnWhicheverRoad() {
        let menu = State<Bool>(false)
        let section = State<String>("today")
        let ground = State<Color>(.red)
        let key: PropertyKey = "BackgroundElement.background"
        func channels(_ patch: HostPatch) -> [String] {
            guard case .replace(let ties, _)? = patch.driven else { return [] }
            return ties.keys.map(\.name)
        }

        let words = Renders().settled(flyout(menu.projectedValue, section.projectedValue)
            .background(ground.projectedValue).pageBackground(.blue).node)
        let state = Renders().settled(flyout(menu.projectedValue, section.projectedValue)
            .background(.red).pageBackground(ground.projectedValue).node)

        XCTAssertNotNil(words.properties[key], "the words stand")
        XCTAssertFalse(channels(words).contains(key.name), "words said over its own state")
        XCTAssertTrue(channels(state).contains(key.name), "a state said over its own words")
    }

    /// Whether the pane is showing is a property, and it is the binding's
    /// value - nothing else says it, so there is nothing to disagree.
    func testWhetherItIsPresentedIsTheBindingsValue() {
        let menu = State<Bool>(true)
        let section = State<String>("today")

        let node = flyout(menu.projectedValue, section.projectedValue).node.built

        XCTAssertEqual(node.properties["showsSidebar"], .bool(true))
    }

    /// Opening it from code is assigning the binding, and what goes out is one
    /// property - the pages themselves did not change.
    func testOpeningItIsAssigningTheBinding() {
        let menu = State<Bool>(false)
        let section = State<String>("today")
        let renders = Renders()

        renders.settled(flyout(menu.projectedValue, section.projectedValue).node)

        menu.wrappedValue = true
        let patch = renders.settled(flyout(menu.projectedValue, section.projectedValue).node)

        XCTAssertEqual(patch.properties["showsSidebar"], .bool(true))
        XCTAssertTrue(patch.children.isEmpty)
    }

    /// A row in the pane is a Button whose handler writes state - here two
    /// writes, "show this section" and "close the menu", which is why the
    /// library ships no flyout item type at all.
    func testARowIsAButtonThatWritesState() {
        let menu = State<Bool>(true)
        let section = State<String>("today")
        let renders = Renders()

        let patch = renders.settled(flyout(menu.projectedValue, section.projectedValue).node)

        let archive = patch.child("sidebar")?.children.first?.children.last
        XCTAssertTrue(renders.fire(archive?.events?["clicked"] ?? -1))

        XCTAssertEqual(section.wrappedValue, "archive")
        XCTAssertFalse(menu.wrappedValue, "and the pane closed itself on the way")

        // Which the next render says in one message: the detail page changed
        // and the pane is no longer showing.
        let next = renders.settled(flyout(menu.projectedValue, section.projectedValue).node)

        XCTAssertEqual(next.properties["showsSidebar"], .bool(false))
        XCTAssertEqual(next.child("detail")?.properties["PageElement.title"], .string("archive"))
    }

    // MARK: - The contract a host reads

    /// The whole thing: a pane with two rows, a detail page that is a whole
    /// navigation stack, and the pane showing.
    func testAPaneAndAStackArriveAsTheSplitsTwoPages() throws {
        let menu = State<Bool>(true)
        let section = State<String>("today")
        let path = State<[Int]>([1])

        let tree = SidebarView {
            MenuPage(section: section.projectedValue, menu: menu.projectedValue)
        } detail: {
            NavigationStack(path.projectedValue) {
                DetailPage(section: "today")
            } destination: { depth in
                DetailPage(section: "level \(depth)")
            }
            .pageTitle("Diary")
            .barBackground(Color(hex: 0x512BD4))
        }
        .showsSidebar(menu.projectedValue)
        .node

        // As the message that brings the pages carries them - with the title
        // each one's view says.
        let split = Renders().settled(tree)

        XCTAssertEqual(split.properties, ["showsSidebar": .bool(true)])
        XCTAssertEqual(split.eventNames, ["showsSidebarChanged"])
        XCTAssertEqual(split.arrangement, [.named("sidebar"), .named("detail")])

        let pane = try XCTUnwrap(split.child("sidebar"))
        XCTAssertEqual(pane.properties["PageElement.title"], .string("Sections"))
        XCTAssertEqual(pane.subtree.filter { $0.type == .button }.map { $0.properties["text"] },
                       [.string("Today"), .string("Archive")])

        let detail = try XCTUnwrap(split.child("detail"))
        XCTAssertEqual(detail.type, .navigationStack)
        XCTAssertEqual(detail.properties["PageElement.title"], .string("Diary"))
        XCTAssertEqual(detail.children.first?.id, .named("root"))
        XCTAssertEqual(Set(detail.children.map(\.id)).count, 2)
        XCTAssertNotNil(detail.arrangement)
        XCTAssertEqual(
            detail.children.map { $0.properties["PageElement.title"] }, [.string("today"), .string("level 1")])
    }

    // MARK: - What comes back

    /// The one report: what is true now. A swipe, a tap outside the pane, the
    /// platform's own button - all of them arrive here.
    func testASwipeWritesTheBinding() {
        let menu = State<Bool>(false)
        let section = State<String>("today")
        let renders = Renders()

        let patch = renders.settled(flyout(menu.projectedValue, section.projectedValue).node)

        XCTAssertTrue(renders.fire(patch.events?["showsSidebarChanged"] ?? -1, with: [.bool(true)]))
        XCTAssertTrue(menu.wrappedValue)
    }

    /// The later `.showsSidebar` wins whole: the user's way in and out is written to its state alone.
    func testOnlyTheLastSidebarBindingIsWritten() throws {
        let first = State(wrappedValue: true)
        let last = State(wrappedValue: true)
        let renders = Renders()
        let patch = renders.settled(
            SidebarView { Text("Sidebar") } detail: { Text("Detail") }
                .showsSidebar(first.projectedValue)
                .showsSidebar(last.projectedValue)
                .node)

        XCTAssertTrue(renders.fire(patch.events?["showsSidebarChanged"] ?? -1, with: [.bool(false)]))
        XCTAssertFalse(last.wrappedValue)
        XCTAssertTrue(first.wrappedValue, "the superseded binding was written")
    }

    /// And a report saying what the binding already holds writes nothing -
    /// the rule that keeps a flyout the AUTHOR opened to one render.
    func testAReportOfWhatIsAlreadyTrueWritesNothing() {
        let menu = State<Bool>(true)
        let section = State<String>("today")
        let renders = Renders()

        let patch = renders.settled(flyout(menu.projectedValue, section.projectedValue).node)

        XCTAssertTrue(renders.fire(patch.events?["showsSidebarChanged"] ?? -1, with: [.bool(true)]))

        XCTAssertTrue(menu.wrappedValue)
        XCTAssertTrue(renders.settled(flyout(menu.projectedValue, section.projectedValue).node).isEmpty,
                      "nothing to say after it")
    }

    /// Where the sidebar stands is the host's to say: the state rides in, written by the platform's place for the
    /// sidebar and by nothing this side sends.
    func testTheSidebarsPlaceIsWrittenByTheHost() throws {
        let (menu, section, overlays) = (State<Bool>(true), State<String>("today"), State<Bool>(false))
        let renders = Renders()

        let patch = renders.settled(
            flyout(menu.projectedValue, section.projectedValue).sidebarOverlays(into: overlays.projectedValue).node)
        let place = try XCTUnwrap(patch.driven?[.sidebarOverlays])

        XCTAssertEqual(place.direction, .in)
        XCTAssertEqual(place.door, .plain)
        moved(place.state, to: [1])
        XCTAssertTrue(overlays.wrappedValue, "over the detail")
        moved(place.state, to: [0])
        XCTAssertFalse(overlays.wrappedValue, "and beside it again")
    }

    /// A payload of the wrong shape leaves the binding alone.
    func testAValueOfTheWrongKindLeavesTheBindingAlone() {
        let menu = State<Bool>(false)
        let section = State<String>("today")
        let renders = Renders()

        let patch = renders.settled(flyout(menu.projectedValue, section.projectedValue).node)

        XCTAssertTrue(renders.fire(patch.events?["showsSidebarChanged"] ?? -1,
                                   with: [.string("true")]))
        XCTAssertFalse(menu.wrappedValue)
    }
}
