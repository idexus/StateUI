// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
import XCTest

/// A key a view takes, heard with the keys held with it.
@MainActor
final class KeyPressTests: XCTestCase {
    /// What a view's handler heard.
    private final class Heard {
        var presses: [KeyPress] = []
    }

    /// A view hears the key it takes and whether Shift was held with it - Tab and Shift-Tab told apart - and a key
    /// it does not take reaches no handler.
    func testAViewHearsTheKeyAndWhatWasHeldWithIt() throws {
        let heard = Heard()
        let renders = Renders()
        let patch = renders.render(TextField("").onKeyPressed([.tab, .pageDown]) { heard.presses.append($0) }.node)
        let pressed = try XCTUnwrap(patch.events?["keyPressed"])

        renders.fire(pressed, with: [Key.tab.memberValue, KeyModifiers.shift.memberValue])
        renders.fire(pressed, with: [Key.tab.memberValue, KeyModifiers().memberValue])
        renders.fire(pressed, with: [Key.pageDown.memberValue, KeyModifiers().memberValue])
        renders.fire(pressed, with: [Key.home.memberValue, KeyModifiers().memberValue])

        XCTAssertEqual(heard.presses, [KeyPress(.tab, modifiers: .shift), KeyPress(.tab), KeyPress(.pageDown)])
    }

    /// An arrangement holds the page that holds the keyboard, so it takes keys as a layout does: a stack of pages,
    /// tabs and a sidebar view each wear the keyboard's tier and write the keys they name.
    func testAnArrangementTakesTheKeysItNames() throws {
        func takesKeys<Element: KeyboardElement>(_ element: Element) -> Element { element }
        let arrangements: [(NodeType, any View)] = [
            (NavigationStackContract.nodeType, takesKeys(NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Root")
            } destination: { _ in Text("Pushed") }).onKeyPressed([.escape]) { _ in }),
            (TabViewContract.nodeType, takesKeys(TabView([0, 1]) { Text("Tab \($0)") }).onKeyPressed([.escape]) { _ in }),
            (SidebarViewContract.nodeType,
             takesKeys(SidebarView { Text("Sidebar") } detail: { Text("Detail") }).onKeyPressed([.escape]) { _ in }),
        ]
        for (type, view) in arrangements {
            XCTAssertEqual(WornMembers.element(type, wears: KeyboardElementContract.self), true, type.name)
            let patch = Renders().render(AnyView(view).node)
            let taken = patch.properties[KeyboardElementContract.keysTaken.token].flatMap([Key].init(memberValue:))
            XCTAssertEqual(taken, [.escape], type.name)
            XCTAssertNotNil(patch.events?["keyPressed"], type.name)
        }
    }

    /// A space and a tab are one key each whichever way they are written: by name, or as the character.
    func testASpaceAndATabAreOneKeyEach() {
        XCTAssertEqual(Key(" "), .space)
        XCTAssertEqual(Key("\t"), .tab)
        XCTAssertNil(Key(" ").character)
        XCTAssertEqual(Key(" ").memberValue, Key.space.memberValue)
    }
}
