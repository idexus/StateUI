// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

@MainActor
final class ArrangementWrapperTests: XCTestCase {
    private struct Screen<Content: View>: View {
        let content: Content
        var body: some View { content }
    }

    private func render(_ view: some View) -> HostPatch {
        let window = Node.window(showing: { Node.page(view) }, session: WindowSession()).built
        return Renders().render(window)
    }

    private func check(_ view: some View, _ type: NodeType) {
        let inset = render(view.safeAreaInset(.bottom) { Text("Unused") })
        let scope = render(view.identityScope(keeping: ["note"]))
        for patch in [inset, scope] {
            XCTAssertEqual(patch.subtree.filter { $0.type == type }.count, 1, type.name)
            XCTAssertFalse(patch.subtree.contains { $0.type == .grid || $0.type == .zStack }, type.name)
            XCTAssertTrue(patch.subtree.contains { $0.type == .text }, type.name)
        }
    }

    func testWrappersPreserveAllArrangementRoots() {
        let path = State<[Int]>([])
        let stack = NavigationStack(path.projectedValue) { Text("Root") } destination: { _ in Text("Next") }
        let tabs = TabView([1, 2]) { i in Text("Tab \(i)") }
        let sidebar = SidebarView { Text("Menu") } detail: { Text("Detail") }

        check(stack, .navigationStack)
        check(tabs, .tabView)
        check(sidebar, .sidebarView)
        check(Screen(content: stack), .navigationStack)
        check(Screen(content: tabs), .tabView)
        check(Screen(content: sidebar), .sidebarView)
        XCTAssertTrue(hasComplained("safeAreaInset requires page content"))
        XCTAssertTrue(hasComplained("identityScope(keeping:) requires page content"))
    }

    func testIgnoringAnInsetInsideTheBodyDoesNotBuildItsBarOrChangeThePage() {
        let path = State<[Int]>([])
        let stack = NavigationStack(path.projectedValue) { Text("Root") } destination: { _ in Text("Next") }
        let inset = Screen(content: stack).safeAreaInset(.top) {
            Text(self.unexpectedBarTitle())
        }
        let patch = render(Screen(content: inset).pageTitle("Notes"))
        let navigation = patch.subtree.first { $0.type == .navigationStack }
        XCTAssertEqual(navigation?.properties["PageElement.title"], .string("Notes"))
        XCTAssertEqual(patch.subtree.filter { $0.type == .text }.count, 1)
    }

    private func unexpectedBarTitle() -> String {
        XCTFail("An ignored bar must never run its builder")
        return "Unused"
    }

    func testAComposedScreenCanRejectBothWrappersAndStillPresentItsStack() {
        let path = State<[Int]>([])
        let sheet = State(wrappedValue: true)
        let content = Screen(content: NavigationStack(path.projectedValue) {
            Text("Root")
        } destination: { _ in Text("Next") })
        let patch = render(Text("Present").sheet(isPresented: sheet.projectedValue) {
            content.pageTitle("Notes")
                .identityScope(keeping: ["note"])
                .safeAreaInset(.top) { Text("Unused") }
        })
        XCTAssertEqual(patch.subtree.filter { $0.type == .navigationStack }.count, 1)
        XCTAssertFalse(patch.subtree.contains { $0.type == .grid || $0.type == .zStack })
    }

    func testOrdinaryContentKeepsBothWrappers() {
        let view = Text("Note").id("note").identityScope(keeping: ["note"])
            .safeAreaInset(.bottom) { Text("Save") }
        let patch = render(view)
        XCTAssertTrue(patch.subtree.contains { $0.type == .grid })
        XCTAssertTrue(patch.subtree.contains { $0.type == .zStack })
        XCTAssertEqual(patch.subtree.filter { $0.type == .text }.count, 2)
    }

    func testAnExplicitlyErasedRootUsesTheNodeItHolds() {
        let path = State<[Int]>([])
        let stack = NavigationStack(path.projectedValue) { Text("Root") } destination: { _ in Text("Next") }
        check(AnyView(stack), .navigationStack)
        let page = render(AnyView(Text("Root")).identityScope(keeping: [1]))
        XCTAssertTrue(page.subtree.contains { $0.type == .zStack })
    }

    func testIgnoringLayoutsPreservesTheErasedViewsLifetimeAcrossBranches() {
        @ViewBuilder func page(_ first: Bool) -> some View {
            if first {
                TabView([1]) { _ in Text("Tab") }
            } else {
                SidebarView { Text("Menu") } detail: { Text("Detail") }
            }
        }
        let fixed = AnyView(TabView([1]) { _ in Text("Tab") })
        let changing = AnyView(page(true))
        for root in [fixed, changing] {
            let expected = Node.page(root.onCreated {}).built.type
            let inset = root.safeAreaInset(.top) { Text("Unused") }
            let scope = root.identityScope(keeping: [1])
            XCTAssertEqual(Node.page(inset.onCreated {}).built.type, expected)
            XCTAssertEqual(Node.page(scope.onCreated {}).built.type, expected)
            XCTAssertEqual(Node.page(AnyView(scope).onCreated {}).built.type, expected)
            XCTAssertEqual(Node.page(scope.safeAreaInset(.top) { Text("Unused") }.onCreated {}).built.type, expected)
        }
        let ordinary = AnyView(Text("Root")).identityScope(keeping: [1])
        XCTAssertEqual(ordinary.onCreated {}.node.type, .zStack)
    }
}
