// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// The tabs, as Swift describes them.
//
// A TabView puts its tabs in the patch as its ARRANGED children - one page
// per tab, in order - and which one is showing as an INDEX into that same list.
// That is the whole protocol going out. Coming back there is one report - which
// page became current - and it writes the bound selection.

import Observation
import XCTest
@_spi(Host) @testable import StateUI

/// An application's own tabs: a typed enum, which is what replaces an index.
private enum Tab: Hashable, CaseIterable {
    case home
    case browse
    case settings
}

/// A tab's page, whose view says its caption and picture - in the message that
/// brings it.
private struct TabPage: View {
    let tab: Tab

    var body: some View {
        AnyView(node: label("\(tab)"))
            .pageTitle("\(tab)")
            .pageIcon("\(tab).png")
    }
}

/// The tab bar under test, over whatever selection is lent to it.
@MainActor
private func tabs(
    _ selection: Binding<Tab>,
    _ offered: [Tab] = Tab.allCases
) -> TabView<Tab> {
    TabView(offered) { tab in
        TabPage(tab: tab)
    }
    .selection(selection.projectedValue)
}

@MainActor
final class TabViewTests: XCTestCase {
    // MARK: - What goes out

    /// The tabs ARE the children, in order, each identified by its own value -
    /// and each arrives with the caption its page's view says.
    func testTheTabsAreTheChildrenOfTheNode() {
        let selection = State<Tab>(.home)
        let patch = Renders().settled(tabs(selection.projectedValue).node)

        XCTAssertEqual(patch.type, "TabView")
        XCTAssertEqual(Set(patch.children.map(\.id)).count, 3)
        XCTAssertNotNil(patch.arrangement)
        XCTAssertEqual(patch.children.map { $0.properties["PageElement.title"] },
                       [.string("home"), .string("browse"), .string("settings")])
    }

    /// The later `.selection` wins whole: the earlier binding neither takes the user's tab nor refuses it.
    func testOnlyTheLastTabSelectionWritesOrRefuses() throws {
        let first = State<Tab>(.browse)
        let last = State<Tab>(.home)
        let renders = Renders()
        let patch = renders.settled(
            tabs(first.projectedValue).selection(last.projectedValue).node)
        let event = try XCTUnwrap(patch.events?[.selectedTabChanged])

        XCTAssertTrue(renders.fire(event, with: [.number(1)]))
        XCTAssertEqual(last.wrappedValue, .browse,
                       "the superseded selection vetoed the current one")
        XCTAssertTrue(renders.fire(event, with: [.number(2)]))
        XCTAssertEqual(first.wrappedValue, .browse,
                       "the superseded selection was written")
        XCTAssertEqual(last.wrappedValue, .settings)
    }

    /// A tab's caption and its picture are the PAGE's, which is where a host
    /// reads them from - so the view a tab shows says them itself.
    func testATabsCaptionAndIconAreThePages() {
        let selection = State<Tab>(.home)
        let patch = Renders().settled(tabs(selection.projectedValue).node)

        XCTAssertEqual(patch.children.first?.properties["PageElement.title"], .string("home"))
        XCTAssertEqual(patch.children.first?.properties["icon"], .string("home.png"))
    }

    /// Which tab is showing is a POSITION in the arranged list beside it - the
    /// same list, so the two cannot mean different things.
    func testTheSelectionIsAnIndexIntoTheChildren() {
        let selection = State<Tab>(.settings)
        let node = tabs(selection.projectedValue).node.built

        XCTAssertEqual(node.properties["selectedTab"], .number(2))
    }

    /// A SELECTION NAMING NO TAB THERE IS SAYS SO: none, -1, where a selection is held - which the host answers with
    /// the tab it shows instead - and nothing where there is no selection at all.
    func testASelectionThatNamesNoTabSaysNone() {
        let selection = State<Tab>(.settings)
        let node = tabs(selection.projectedValue, [.home, .browse]).node.built

        XCTAssertEqual(node.properties["selectedTab"], .number(-1))
        XCTAssertEqual(node.children.count, 2)
        XCTAssertNil(TabView([Tab.home]) { TabPage(tab: $0) }.node.built.properties["selectedTab"])
    }

    /// Identity is the tab's VALUE and nothing else - not its position, which
    /// is what lets the tabs be reordered without their pages being rebuilt.
    /// (A navigation stack is the other way round, and for a reason: the same
    /// route twice is a legal stack, the same tab twice is a mistake.)
    func testATabIsIdentifiedByItsValueAlone() {
        let selection = State<Tab>(.home)
        let renders = Renders()

        let before = renders.settled(tabs(selection.projectedValue).node).children.map(\.id)

        let patch = renders.settled(
            tabs(selection.projectedValue, [.settings, .home, .browse]).node)

        XCTAssertTrue(patch.arranged, "the tabs moved, so the arrangement is described")
        XCTAssertEqual(patch.children.map(\.id), [before[2], before[0], before[1]])
        XCTAssertTrue(patch.children.allSatisfy { $0.isEmpty },
                      "every page moved and none of them was built again")
    }

    /// Selecting a tab from code is assigning the binding, and what goes out is
    /// one property - no rearrangement, because nothing was rearranged.
    func testSelectingATabIsAssigningTheBinding() {
        let selection = State<Tab>(.home)
        let renders = Renders()

        renders.settled(tabs(selection.projectedValue).node)

        selection.wrappedValue = .browse
        let patch = renders.settled(tabs(selection.projectedValue).node)

        XCTAssertEqual(patch.properties["selectedTab"], .number(1))
        XCTAssertFalse(patch.arranged, "the tabs themselves did not move")
        XCTAssertTrue(patch.children.isEmpty, "and none of the pages changed")
    }

    /// Tabs are data like anything else here, so a tab bar can grow.
    func testATabBarCanGrow() {
        let selection = State<Tab>(.home)
        let renders = Renders()

        renders.settled(tabs(selection.projectedValue, [.home]).node)

        let patch = renders.settled(tabs(selection.projectedValue, [.home, .settings]).node)

        XCTAssertTrue(patch.arranged)
        XCTAssertEqual(patch.children.count, 2)
        XCTAssertTrue(patch.children[0].isEmpty, "the tab that was already there")
    }

    /// And a tab bar with nothing in it is describable - an application whose
    /// tabs are loaded starts there, empty until something is put in it.
    func testATabBarCanBeEmpty() {
        let selection = State<Tab>(.home)
        let node = tabs(selection.projectedValue, []).node.built

        XCTAssertEqual(node.children.count, 0)
        XCTAssertEqual(node.properties["selectedTab"], .number(-1), "its tab named none there is")
    }

    /// The ordinary shape of a tabbed application: every tab holds a stack of
    /// its own, and the tab's caption is the STACK's - which, standing where a
    /// page stands, takes the title and the icon written on it.
    func testATabCanHoldAWholeStack() throws {
        let selection = State<Tab>(.home)
        let path = State<[Int]>([1])

        let patch = Renders().render(TabView([Tab.home]) { _ in
            NavigationStack(path.projectedValue) {
                TabPage(tab: .home)
            } destination: { _ in
                TabPage(tab: .browse)
            }
            .pageTitle("Home")
            .pageIcon("house.png")
        }
        .selection(selection.projectedValue)
        .node)

        let stack = try XCTUnwrap(patch.children.first)

        XCTAssertEqual(stack.type, "NavigationStack")
        XCTAssertEqual(patch.children.count, 1, "one tab holds the whole stack")
        XCTAssertEqual(stack.properties["PageElement.title"], .string("Home"))
        XCTAssertEqual(stack.properties["icon"], .string("house.png"))
        XCTAssertEqual(stack.children.count, 2, "the root and the one route")
    }

    // MARK: - The bar

    /// A tab arrangement can supply a flat bar background. The native selector
    /// owns how selected and unselected states are distinguished.
    func testTheBarIsTheTabsOwnProperty() {
        let selection = State<Tab>(.home)

        let node = tabs(selection.projectedValue)
            .barBackground(Color(hex: 0x512BD4))
            .node
            .built

        XCTAssertEqual(node.properties["barBackground"], Color(hex: 0x512BD4).memberValue)
        XCTAssertNil(node.children.first?.built.properties["barBackground"],
                     "the page under the arrangement does not own its bar")
    }

    /// The same promise `testEveryModifierIsExercised` makes a control. A page
    /// has no control case, so this is where a modifier of its own is
    /// covered - and it reads the SOURCE, so a property added tomorrow and
    /// written nowhere names itself here.
    func testEveryTabViewModifierIsExercised() throws {
        let selection = State<Tab>(.home)

        let sent = Set(
            tabs(selection.projectedValue)
                .barBackground(.black)
                .node
                .built
                .properties
                .keys
                .map { $0.memberName })

        let declared = try SourceTree.propertyKeys(in: "TabView.swift")

        XCTAssertFalse(declared.isEmpty, "the scan found nothing TabView.swift writes")

        let missing = declared.subtracting(sent).sorted()

        XCTAssertTrue(missing.isEmpty, """
            TabView.swift declares \(missing.joined(separator: ", ")), which \
            this test does not write.

            A page has no control case - add the modifier here and exercise \
            it through every native host.
            """)
    }

    // MARK: - The contract a host reads

    /// The whole thing: a tab bar with its background, a tab holding
    /// a navigation stack that carries its own caption, and a tab that is a
    /// plain page - with the second one showing.
    func testTheTabsArriveWithTheSecondShowing() throws {
        let selection = State<Tab>(.settings)
        let path = State<[Int]>([])

        let tree = TabView([Tab.home, .settings]) { tab in
            switch tab {
            case .home:
                NavigationStack(path.projectedValue) {
                    TabPage(tab: .home)
                } destination: { _ in
                    TabPage(tab: .browse)
                }
                .pageTitle("Home")
                .pageIcon("house.png")

            default:
                TabPage(tab: tab)
            }
        }
        .selection(selection.projectedValue)
        .barBackground(Color(hex: 0x512BD4))
        .node

        // As the message that brings the tabs carries them - with the caption
        // and picture each page's view says.
        let tabs = Renders().settled(tree)

        XCTAssertEqual(tabs.properties, [
            "barBackground": Color(hex: 0x512BD4).memberValue, "selectedTab": .number(1),
        ])
        XCTAssertEqual(tabs.eventNames, ["selectedTabChanged", "tabShownInstead"])
        XCTAssertNotNil(tabs.arrangement)
        XCTAssertEqual(tabs.children.count, 2)
        XCTAssertEqual(Set(tabs.children.map(\.id)).count, 2)

        let home = try XCTUnwrap(tabs.children.first)
        XCTAssertEqual(home.properties, ["icon": .string("house.png"), "PageElement.title": .string("Home")])
        XCTAssertEqual(
            home.child("root")?.properties, ["icon": .string("home.png"), "PageElement.title": .string("home")])
        XCTAssertEqual(tabs.children.dropFirst().first?.properties, ["icon": .string("settings.png"), "PageElement.title": .string("settings")])
    }

    // MARK: - What comes back

    /// The one report: which page is showing now. It writes the binding, and
    /// the render that follows finds the platform already right.
    func testASelectedTabIsWrittenToTheBinding() {
        let selection = State<Tab>(.home)
        let renders = Renders()

        let patch = renders.settled(tabs(selection.projectedValue).node)

        XCTAssertTrue(renders.fire(patch.events?["selectedTabChanged"] ?? -1, with: [.number(2)]))
        XCTAssertEqual(selection.wrappedValue, .settings)
    }

    /// A report about the tab already showing writes nothing. Both sides guard
    /// it - the host does not send one, and this does not act on one - because
    /// a binding written with the value it holds is a render nobody asked for.
    func testAReportForTheTabAlreadyShowingWritesNothing() {
        let selection = State<Tab>(.browse)
        let renders = Renders()

        let patch = renders.settled(tabs(selection.projectedValue).node)
        let before = renders.settled(tabs(selection.projectedValue).node)

        XCTAssertTrue(before.isEmpty, "nothing to say before the report either")
        XCTAssertTrue(renders.fire(patch.events?["selectedTabChanged"] ?? -1, with: [.number(1)]))

        XCTAssertEqual(selection.wrappedValue, .browse)
        XCTAssertTrue(renders.settled(tabs(selection.projectedValue).node).isEmpty,
                      "and nothing to say after it")
    }

    /// An index naming no tab leaves the selection alone - the rule every typed
    /// report in this library follows, and the one that makes a report arriving
    /// after the tabs changed harmless.
    func testAnIndexOutsideTheTabsLeavesTheSelectionAlone() {
        let selection = State<Tab>(.home)
        let renders = Renders()

        let patch = renders.settled(tabs(selection.projectedValue, [.home, .browse]).node)
        let reported = patch.events?["selectedTabChanged"] ?? -1

        XCTAssertTrue(renders.fire(reported, with: [.number(7)]))
        XCTAssertEqual(selection.wrappedValue, .home)

        XCTAssertTrue(renders.fire(reported, with: [.number(-1)]))
        XCTAssertEqual(selection.wrappedValue, .home)
    }

    /// A payload of the wrong shape leaves it alone too.
    func testAValueOfTheWrongKindLeavesTheSelectionAlone() {
        let selection = State<Tab>(.home)
        let renders = Renders()

        let patch = renders.settled(tabs(selection.projectedValue).node)

        XCTAssertTrue(renders.fire(patch.events?["selectedTabChanged"] ?? -1,
                                   with: [.string("settings")]))
        XCTAssertEqual(selection.wrappedValue, .home)
    }

    // MARK: - The selection is a modifier

    /// A tab bar with no selection at all: the tabs are still described, and
    /// nothing says which is current or listens for one.
    ///
    /// This is what `Picker` without `selectedIndex` already does: the control
    /// remains usable without reporting its current selection into state.
    func testTabsWithoutASelectionDescribeThemselvesAndReportNothing() {
        let node = TabView(Tab.allCases) { TabPage(tab: $0) }.node.built

        XCTAssertEqual(node.children.map { $0.id }, ["home", "browse", "settings"])
        XCTAssertNil(node.properties["selectedTab"], "nothing says which tab is showing")
        XCTAssertTrue(node.events.isEmpty, "and nothing is listening for one")
    }

    // MARK: - Hearing the user's selection

    /// THE USER'S SELECTION IS HEARD AFTER ITS WRITE, written in either order: the handler reads the state as it now
    /// stands, once.
    func testTheUsersSelectionIsHeardAfterItsWriteInEitherOrder() {
        for observerFirst in [false, true] {
            let selection = State<Tab>(.home)
            var heard: [Tab] = []
            let bar = TabView(Tab.allCases) { TabPage(tab: $0) }
            let view = observerFirst
                ? bar.onSelectionChanged { heard.append(selection.wrappedValue) }.selection(selection.projectedValue)
                : bar.selection(selection.projectedValue).onSelectionChanged { heard.append(selection.wrappedValue) }
            let renders = Renders()
            let patch = renders.settled(view.node)

            XCTAssertTrue(renders.fire(patch.events?["selectedTabChanged"] ?? -1, with: [.number(2)]))
            XCTAssertEqual(heard, [.settings], "the observer written first: \(observerFirst)")
        }
    }

    /// WITHOUT A STATE THE USER'S SELECTION IS HEARD STILL, once.
    func testTheUsersSelectionIsHeardWithoutAState() {
        var heard = 0
        let renders = Renders()
        let patch = renders.settled(TabView(Tab.allCases) { TabPage(tab: $0) }.onSelectionChanged { heard += 1 }.node)

        XCTAssertTrue(renders.fire(patch.events?["selectedTabChanged"] ?? -1, with: [.number(1)]))
        XCTAssertEqual(heard, 1)
    }

    /// THE TAB THE STATE HOLDS, CHOSEN AGAIN, IS HEARD BY NONE AND TAKES NO GATE; another tab runs a handler through
    /// it - by its own policy or a shared gate alike.
    func testTheTabTheStateHoldsChosenAgainTakesNoGate() {
        for shared in [false, true] {
            let selection = State<Tab>(.home)
            let gate = Gate(.ignoreWhileRunning)
            let bar = TabView(Tab.allCases) { TabPage(tab: $0) }.selection(selection.projectedValue)
            let observed = shared
                ? bar.onSelectionChanged(policy: .through(gate)) { try await Task.sleep(for: .seconds(60)) }
                : bar.onSelectionChanged(policy: .ignoreWhileRunning) { try await Task.sleep(for: .seconds(60)) }
            let renders = Renders()
            let patch = renders.settled(observed.node)
            let changed = patch.events?["selectedTabChanged"] ?? -1
            defer {
                renders.render(Text("gone").node)
                stateUIRunJobs()
            }

            renders.fire(changed, with: [.number(0)])
            stateUIRunJobs()
            if shared { XCTAssertFalse(gate.isBusy, "the tab it holds chosen again takes no gate") }
            XCTAssertEqual(selection.wrappedValue, .home)

            renders.fire(changed, with: [.number(1)])
            stateUIRunJobs()
            XCTAssertEqual(selection.wrappedValue, .browse, "written outside the observer's gate")
            if shared { XCTAssertTrue(gate.isBusy, "another tab runs the handler through it") }

            renders.fire(changed, with: [.number(2)])
            stateUIRunJobs()
            XCTAssertEqual(selection.wrappedValue, .settings, "a choice while the gate is busy is written still")
        }
    }

    /// THE USER'S TAB TAKES A CONVERTED STATE'S WAY BACK AS THE USER'S: the source takes what the way back proposes -
    /// here a number it reads back as another tab - as a toggle's gesture does, where a program's write of it is
    /// refused.
    func testTheUsersTabTakesAConvertedStatesWayBackAsTheUsers() {
        let source = State(wrappedValue: 0)
        let tab = source.projectedValue.convert({ $0 >= 10 ? 2 : 0 }, back: { $0 == 2 ? 9 : 0 })
        let renders = Renders()
        let patch = renders.settled(TabView([0, 1, 2]) { Text("\($0)") }.selection(tab).node)

        XCTAssertTrue(renders.fire(patch.events?["selectedTabChanged"] ?? -1, with: [.number(2)]))
        XCTAssertEqual(source.wrappedValue, 9, "the source took the way back")
    }

    // MARK: - The tab shown instead

    /// THE TAB SHOWN INSTEAD LANDS ON THE SELECTION: where the selected tab went and the host shows another, the
    /// selection follows it - heard by no observer, through no gate.
    func testTheTabShownInsteadLandsOnTheSelection() {
        let selection = State<Tab>(.browse)
        let gate = Gate(.ignoreWhileRunning)
        var heard = 0
        let renders = Renders()
        let patch = renders.settled(tabs(selection.projectedValue, [.home]).onSelectionChanged { heard += 1 }
            .onSelectionChanged(policy: .through(gate)) { try await Task.sleep(for: .seconds(60)) }.node)
        defer {
            renders.render(Text("gone").node)
            stateUIRunJobs()
        }

        XCTAssertTrue(renders.fire(patch.events?["tabShownInstead"] ?? -1, with: [.number(0)]))
        stateUIRunJobs()
        XCTAssertEqual(selection.wrappedValue, .home, "the tab shown")
        XCTAssertEqual(heard, 0, "no observer hears it")
        XCTAssertFalse(gate.isBusy, "no gate taken")
    }

    /// A TAB SHOWN INSTEAD THAT NAMES NO TAB WRITES NOTHING: told after the turn that showed it, it may arrive once
    /// the tabs changed again - its index past them, or none left.
    func testATabShownInsteadNamingNoTabWritesNothing() {
        for standing in [[Tab.home], []] {
            let selection = State<Tab>(.browse)
            let renders = Renders()
            let patch = renders.settled(tabs(selection.projectedValue, standing).node)
            let told = patch.events?["tabShownInstead"] ?? -1

            for index in [1.0, 7, -1] {
                XCTAssertTrue(renders.fire(told, with: [.number(index)]))
                XCTAssertEqual(selection.wrappedValue, .browse, "\(index) among \(standing.count) tabs")
            }
        }
    }

    /// A SELECTION THAT CANNOT TAKE THE TAB SHOWN KEEPS ITS SOURCE: a converted one with no way back writes nothing,
    /// and nothing asks again.
    func testASelectionThatCannotTakeTheTabShownKeepsItsSource() {
        let source = State(wrappedValue: 7)
        let tab = source.projectedValue.convert({ $0 })
        let renders = Renders()
        let patch = renders.settled(TabView([0, 1]) { Text("\($0)") }.selection(tab).node)

        XCTAssertTrue(renders.fire(patch.events?["tabShownInstead"] ?? -1, with: [.number(1)]))
        XCTAssertEqual(source.wrappedValue, 7, "the source's own value kept")
    }

    /// A TAB THE SELECTION CANNOT TAKE IS NO SELECTION: nobody hears it, and the tab the state holds is shown again.
    func testASelectionThatLandsNowhereIsHeardByNone() throws {
        let source = State(wrappedValue: 0)
        let held = State(wrappedValue: [Tab.home])
        var heard = 0
        let oneWay = TabView([0, 1]) { Text("\($0)") }
            .selection(source.projectedValue.convert { $0 }).onSelectionChanged { heard += 1 }
        let borrowed = TabView(Tab.allCases) { TabPage(tab: $0) }
            .selection(held.projectedValue[0]).onSelectionChanged { heard += 1 }
        for (node, before) in [(oneWay.node, {}), (borrowed.node, { held.wrappedValue = [] })] {
            let renders = Renders()
            let patch = renders.settled(node)
            Renderer.shared.clearInvalidation()
            before()

            XCTAssertTrue(renders.fire(patch.events?[.selectedTabChanged] ?? -1, with: [.number(1)]))
            XCTAssertEqual(heard, 0)
            guard source.wrappedValue == 0, held.wrappedValue == [.home] else { continue }
            let again = renders.revisit(changed: Renderer.shared.pendingChanges)
            XCTAssertEqual(again.properties[.selectedTab], .number(0), "the tab the state holds")
        }
        XCTAssertEqual(held.wrappedValue, [])
    }

    /// The tab the host shows in place of one that went is told late: a state naming a tab since keeps it.
    func testALateFallbackDoesNotReplaceANewerValidSelection() throws {
        let selection = State<Tab>(.settings)
        let renders = Renders()
        let patch = renders.settled(
            tabs(selection.projectedValue, [.home, .browse]).node)
        let event = try XCTUnwrap(patch.events?["tabShownInstead"])

        selection.wrappedValue = .browse
        XCTAssertTrue(renders.fire(event, with: [.number(0)]))
        XCTAssertEqual(selection.wrappedValue, .browse,
                       "the late fallback overwrote a valid selection")
    }

    /// A tab chosen on the model shown before the owner took another edits neither.
    func testATabChosenBeforeTheReplacementModelIsShownEditsNeither() throws {
        let (first, second) = (Shelf(), Shelf())
        let owner = State(wrappedValue: first)
        var heard = 0
        let renders = Renders()
        let patch = renders.settled(tabs(owner.projectedValue.tab).onSelectionChanged { heard += 1 }.node)
        let event = try XCTUnwrap(patch.events?[.selectedTabChanged])

        Renderer.shared.clearInvalidation()
        owner.wrappedValue = second
        XCTAssertTrue(renders.fire(event, with: [.number(1)]))
        XCTAssertEqual([first.tab, second.tab], [.home, .home], "a choice made on the first shelf edited its replacement")
        XCTAssertEqual(heard, 0)

        renders.revisit(changed: Renderer.shared.pendingChanges)
        XCTAssertTrue(renders.fire(event, with: [.number(1)]))
        XCTAssertEqual([first.tab, second.tab], [.home, .browse])
        XCTAssertEqual(heard, 1)
    }
}

/// A model of somebody else's, holding what the user chooses.
@MainActor @Observable
private final class Shelf {
    var tab = Tab.home
}
