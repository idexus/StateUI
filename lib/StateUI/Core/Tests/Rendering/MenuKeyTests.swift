// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Synchronization
import XCTest
@_spi(Host) @testable import StateUI

private final class MenuKeyOwner: Hashable {
    let value: Int
    init(_ value: Int) { self.value = value }
    static func == (lhs: MenuKeyOwner, rhs: MenuKeyOwner) -> Bool { lhs.value == rhs.value }
    func hash(into hasher: inout Hasher) { hasher.combine(value) }
}

@MainActor
final class MenuKeyTests: XCTestCase {
    /// The menu `menu` is one level down in another menu or on the menu bar: the element whose key these tests read.
    private func submenu(_ menu: Menu) -> Node {
        Menu.entry(of: menu.node).made
    }

    func testMenuKeysAccompanyCompleteDescriptionsAndNotPartialChanges() throws {
        let renders = Renders()
        let first = renders.render(submenu(Menu("One") {}.id(1)))
        let key = try XCTUnwrap(first.menuKey)
        let changed = renders.render(submenu(Menu("Two") {}.id(1)))
        XCTAssertNil(changed.menuKey)
        XCTAssertEqual(first.merging(changed).menuKey, key)
        XCTAssertEqual(renders.renderFromScratch(submenu(Menu("Two") {}.id(1))).menuKey, key)

        let replaced = renders.render(MenuItem("Entry").id(1).node)
        XCTAssertTrue(replaced.replace)
        XCTAssertEqual(replaced.menuKey, key)
        let plain = renders.render(Text("Plain").id(1).node)
        XCTAssertTrue(plain.replace)
        XCTAssertNil(plain.menuKey)
        XCTAssertNil(replaced.merging(plain).menuKey)
    }

    func testTheLastLiveMenuReleasesItsIdentityAndAReinsertionGetsANewKey() throws {
        let renders = Renders()
        var owner: MenuKeyOwner? = MenuKeyOwner(1)
        weak let released = owner
        func tree(_ owner: MenuKeyOwner?, count: Int) -> Node {
            let bars = owner.map { owner in
                (0..<count).map { index in
                    Node(contract: MenuBarContract.self, id: "bar\(index)", children: [submenu(Menu("Menu") {}.id(owner))])
                }
            } ?? []
            return Node(contract: PageContract.self, id: "page", children: bars)
        }
        let first = renders.render(tree(owner, count: 2)).subtree.filter { $0.type == .menu }.compactMap(\.menuKey)
        XCTAssertEqual(first.count, 2)
        XCTAssertEqual(first[0], first[1])
        owner = nil
        XCTAssertNotNil(released)

        _ = renders.render(tree(released, count: 1))
        XCTAssertNotNil(released, "one live declaration still owns the shared key")
        _ = renders.render(tree(nil, count: 0))
        XCTAssertNil(released, "the lookup book must not own an authored identity")

        let returned = renders.render(tree(MenuKeyOwner(1), count: 1)).subtree.first { $0.type == .menu }?.menuKey
        XCTAssertNotNil(returned)
        XCTAssertNotEqual(returned, first[0])
    }

    func testEqualLiveSetMenuIdentitiesProduceTheSameSemanticKey() throws {
        let values = (0..<64).map { _ in Set(0..<16) }
        let keys = try values.map { value in
            try XCTUnwrap(Renders().render(submenu(Menu("Menu") {}.id(value))).menuKey)
        }
        XCTAssertEqual(Set(keys).count, 1)
    }

    /// A menu joins the platform's by `.joins` alone: a `StandardMenu` given to `.id` is a value like any other, and
    /// `.id` after a join is said and leaves the join standing.
    func testOnlyAJoinNamesThePlatformsMenu() throws {
        let heard = Mutex<[String]>([])
        Complaints.route { complaint in heard.withLock { $0.append(complaint.message) } }
        defer { Complaints.route(to: nil) }

        XCTAssertEqual(Renders().render(submenu(Menu("Plik") {}.joins(.file))).menuKey, .standard(.file))
        let byId = try XCTUnwrap(Renders().render(submenu(Menu("Plik") {}.id(StandardMenu.file))).menuKey)
        XCTAssertNotEqual(byId, .standard(.file), "an id joins none of the platform's menus")

        XCTAssertEqual(Renders().render(submenu(Menu("Plik") {}.joins(.file).id("plik"))).menuKey, .standard(.file))
        XCTAssertEqual(heard.withLock { $0.count }, 1, "the id beside the join is said")
    }

    func testAHandleOnNoListInventsNoItemToken() async throws {
        _ = drainedActs()
        do {
            try await Control<ItemsView<Int>>().scroll(to: 500)
            XCTFail("an unbuilt list has no target")
        } catch StateUIError.controlOnNoView {
        } catch {
            XCTFail("unexpected error: \(error)")
        }
        XCTAssertTrue(drainedActs().isEmpty)
    }
}
