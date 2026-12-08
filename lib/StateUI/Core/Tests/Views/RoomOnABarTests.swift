// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
import XCTest

/// A `Spacer` written on a bar is the bar's own room, in a group of its own: who it is kept, its width the bar's fixed
/// space, what a bar cannot show left out by name.
@MainActor
final class RoomOnABarTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    /// The bar's groups a page holding `items` is handed, as patches.
    private func bar(@ToolbarBuilder _ items: @escaping () -> ToolbarContent) -> [HostPatch] {
        Renders().render(VStack { Text("Page").toolbar(.top, items) }.node)
            .subtree.filter { $0.type == ToolbarGroupContract.nodeType }
    }

    func testASpacerOnABarIsTheBarsRoomFlexibleOrOfItsWidth() throws {
        let groups = bar {
            Spacer()
            Spacer().width(12)
        }
        let spaces = groups.compactMap(\.children.first)
        XCTAssertEqual(spaces.map(\.type), [ToolbarSpacerContract.nodeType, ToolbarSpacerContract.nodeType])
        XCTAssertNil(spaces[0].properties[ToolbarSpacerContract.width.token], "flexible")
        XCTAssertEqual(spaces[1].properties[ToolbarSpacerContract.width.token], .number(12), "the bar's fixed space")
    }

    func testWhatABarCannotShowOfItIsLeftOutByName() throws {
        let groups = bar { Spacer().preferredWidth(24).background(.red) }
        XCTAssertEqual(groups.compactMap(\.children.first).map { $0.properties.isEmpty }, [true])
        XCTAssertTrue(hasComplained(Spacer.leftOutOfABar))
    }

    func testOneHiddenForGoodStandsNowhereAndOneFromAStateStandsAsItSays() throws {
        XCTAssertEqual(bar { Spacer().isVisible(false) }.count, 0)

        for shown in [false, true] {
            let state = State(wrappedValue: shown)
            let groups = bar { Spacer().isVisible(state.projectedValue) }
            XCTAssertEqual(groups.count, shown ? 1 : 0, "it stands as the state says, as a lone item does")
        }
    }
}
