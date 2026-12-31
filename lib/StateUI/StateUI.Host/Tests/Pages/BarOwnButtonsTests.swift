// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// The look a bar's own buttons wear: the application's look of its bar's actions, at its edge, in the user's state.
@MainActor
final class BarOwnButtonsTests: XCTestCase {
    /// The look of the bar's actions is the own buttons' too, its hovered state as the pointer comes, over the box
    /// the look of its groups gives them - at the bottom, the bottom's over it.
    func testTheOwnButtonsWearTheLookOfTheBarsActions() throws {
        StyledBarApplication.register()
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()

        XCTAssertEqual(BarOwnButtons.look(pressed: false, hovered: false, edge: .top)[.background],
                       Material.color(Color(hex: 0x008000)).memberValue)
        XCTAssertEqual(BarOwnButtons.look(pressed: false, hovered: true, edge: .top)[.background],
                       Material.color(Color(hex: 0x0000FF)).memberValue)
        XCTAssertEqual(BarOwnButtons.look(pressed: false, hovered: false, edge: .top)[BorderElementContract.stroke.token],
                       Brush.solidColor(Color(hex: 0x808080)).memberValue, "the group's outline")
        XCTAssertEqual(BarOwnButtons.look(pressed: false, hovered: false, edge: .bottom)[.background],
                       Material.color(Color(hex: 0xFF0000)).memberValue, "the bottom's look over the role's")
        XCTAssertEqual(BarOwnButtons.look(pressed: false, hovered: false, edge: .bottom)[BorderElementContract.stroke.token],
                       Brush.solidColor(Color(hex: 0x808080)).memberValue, "the role's group under it")
    }
}

private struct StyledBarApplication: Application {
    @Environment(\.application) private var application

    init() {
        application.styles = StyleSheet {
            Style<ToolbarGroup>(.toolbarGroup).background(.white).stroke(.gray)
            Style<Button>(.toolbarButton)
                .background(.green)
                .controlState(.hovered) { $0.background(.blue) }
            Style<Button>(.toolbarButton(.bottom)).background(.red)
        }
    }

    var body: some Scene {
        WindowGroup {
            Text("Notes").pageTitle("Notes").toolbar { Button("Save") }
        }
    }
}
