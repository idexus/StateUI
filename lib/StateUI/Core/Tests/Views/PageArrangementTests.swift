// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
import XCTest

/// A type of the application's that says it arranges pages, holding a layout: it arranges none.
private struct Pretending: PageArrangement {
    var node = VStack { Text("Body") }.node
}

/// An arrangement of pages keeps an inset written on it its own, and stays the arrangement it is: its own modifiers
/// follow the inset in any order, and code over any arrangement keeps one.
@MainActor
final class PageArrangementTests: XCTestCase {
    private let path = State(wrappedValue: [Int]())

    private func stack() -> NavigationStack {
        NavigationStack(path.projectedValue) { Text("Root") } destination: { Text("\($0)") }
    }

    private func insets(of node: Node) -> Int { node.children.count { $0.type == SafeAreaInsetContract.nodeType } }

    /// AN ARRANGEMENT TAKES ITS OWN MODIFIERS ON EITHER SIDE OF ITS INSET: the order changes nothing it holds.
    func testAnArrangementTakesItsOwnModifiersOnEitherSideOfItsInset() {
        let after: NavigationStack = stack().safeAreaInset(edge: .top) { Text("Banner") }.barBackground(.red)
        let before: NavigationStack = stack().barBackground(.red).safeAreaInset(edge: .top) { Text("Banner") }

        XCTAssertNotNil(after.node.properties[BarElementContract.barBackground.token], "its bar after its inset")
        XCTAssertEqual(after.node.properties, before.node.properties, "the same either way")
        XCTAssertEqual(after.node.children.map(\.type), before.node.children.map(\.type))
        XCTAssertEqual(insets(of: after.node), 1, "its inset its own")
    }

    /// TABS TAKE THEIR SELECTION, A SIDEBAR VIEW ITS SIDEBAR'S SHOWING AND BACKGROUND, AFTER AN INSET.
    func testTabsAndASidebarViewTakeTheirModifiersAfterAnInset() {
        let tab = State(wrappedValue: 0)
        let shown = State(wrappedValue: true)
        let tabs: TabView<Int> = TabView([0, 1]) { Text("Tab \($0)") }
            .safeAreaInset(edge: .bottom) { Text("Status") }
            .selection(tab.projectedValue)
        let sidebar: SidebarView = SidebarView { Text("Sidebar") } detail: { Text("Detail") }
            .safeAreaInset(edge: .top) { Text("Banner") }
            .showsSidebar(shown.projectedValue)
            .sidebarBackground(.red)

        XCTAssertEqual(insets(of: tabs.node), 1)
        XCTAssertEqual(Renders().render(tabs.node).properties[TabViewContract.selectedTab.token], .number(0),
                       "the selection lent by a state")
        XCTAssertEqual(insets(of: sidebar.node), 1)
        XCTAssertEqual(Renders().render(sidebar.node).properties[SidebarViewContract.showsSidebar.token], .bool(true),
                       "the sidebar's showing")
        XCTAssertNotNil(sidebar.node.properties[SidebarViewContract.sidebarBackground.token], "its background")
    }

    /// CODE OVER ANY ARRANGEMENT KEEPS IT ONE THROUGH ITS INSETS AND ITS BAR.
    func testCodeOverAnyArrangementKeepsItOne() {
        func announced<Arranged: PageArrangement>(_ arrangement: Arranged) -> Arranged {
            arrangement
                .safeAreaInset(edge: .top) { Text("Announcement") }
                .safeAreaInset(edge: .bottom) { Text("Status") }
                .barBackground(.red)
        }
        let announcedStack = announced(stack())
        XCTAssertEqual(announcedStack.node.type, NavigationStackContract.nodeType)
        XCTAssertEqual(insets(of: announcedStack.node), 2)
        XCTAssertNotNil(announcedStack.node.properties[BarElementContract.barBackground.token])
    }

    /// CODE OVER ANY VIEW STANDS AN INSET AROUND AN ARRANGEMENT AS THE ARRANGEMENT'S OWN, and around another view as
    /// a view of its own.
    func testCodeOverAnyViewStandsAnArrangementsInsetAsItsOwn() {
        func inset<Shown: View>(_ view: Shown) -> some View { view.safeAreaInset(edge: .top) { Text("Banner") } }
        let aroundStack = inset(stack()).node
        XCTAssertEqual(aroundStack.type, NavigationStackContract.nodeType, "the stack stays where a page stands")
        XCTAssertEqual(insets(of: aroundStack), 1)
        XCTAssertEqual(inset(Text("Body")).node.type, SafeAreaInsetContract.nodeType, "words get an inset around them")
    }

    /// AN INSET'S CONTENT IS BUILT ONCE, whichever way it stands.
    func testAnInsetsContentIsBuiltOnce() {
        var built = 0
        func banner() -> Text {
            built += 1
            return Text("Banner")
        }
        _ = stack().safeAreaInset(edge: .top) { banner() }
        XCTAssertEqual(built, 1, "around an arrangement")
        _ = Text("Body").safeAreaInset(edge: .top) { banner() }
        XCTAssertEqual(built, 2, "around words")
    }

    /// A TYPE OF THE APPLICATION'S SAYING IT ARRANGES PAGES ARRANGES NONE: an inset written on it is left out, and
    /// said, rather than hung on its layout as an arrangement's own.
    func testATypeOfTheApplicationsArrangesNoPages() {
        let before = SaidOnce.shared.everySaid.count
        var built = 0
        func banner() -> Text {
            built += 1
            return Text("Banner")
        }
        let pretending = Pretending().safeAreaInset(edge: .top) { banner() }
        XCTAssertEqual(insets(of: pretending.node), 0, "no inset hung on its layout")
        XCTAssertEqual(built, 0, "its content never built")
        XCTAssertTrue(SaidOnce.shared.everySaid.dropFirst(before).contains { $0.contains("arranges no pages") },
                      "and said")
    }
}
