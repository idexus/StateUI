// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@_spi(Host) import StateUIConformance
import XCTest
@testable import StateUIWinUI
@testable import StateUIWinUIDriver

private enum Sheet: SplitItem, Hashable { case one, two, three }

/// A workspace the tree disables keeps the hand from itself alone: a control beside it still takes a press.
final class WinUISplitWorkspaceTests: XCTestCase {
    @MainActor
    private final class Count {
        var value = 0
    }

    func testAButtonBesideADisabledWorkspaceTakesItsPress() throws {
        let pressed = try onUIThread { () -> Int in
            let driver = WinUIDriver()
            let count = Count()
            let tree = driver.start(clock: nil, reducesMotion: true) {
                Specimens.page("SplitWorkspace", [Write(EnabledElementContract.isEnabled, false)], beside: [
                    Button("Change").onClicked { count.value += 1 }.id("change"),
                ])
            }
            let change = try XCTUnwrap(tree.root?.first(id: .named("change")))
            try driver.perform(.activate, on: change)
            for _ in 0..<150 {
                guard count.value == 0 else { break }
                driver.step()
            }
            return count.value
        }
        XCTAssertEqual(pressed, 1, "the button beside the workspace takes the press")
    }

    /// A tab is dragged as WinUI's own drag and drop: no drag of its own press, carried in a drag the relay tells its
    /// way. Taken away, it writes nothing; let go where the workspace takes it, it moves the tab with one write.
    func testATabIsDraggedAsWinUIsOwnDragAndDropAndOneTakenAwayWritesNothing() throws {
        let (writes, rest) = try onUIThread { () -> (writes: [Int], rest: [String]) in
            let layout = State(wrappedValue: SplitLayout<Sheet>(.columns(.group([.one, .two]), .group([.three]))))
            let revision = layout.wrappedValue.revision
            let driver = WinUIDriver()
            let tree = driver.start(clock: nil, reducesMotion: true) {
                SplitWorkspace(layout.projectedValue) { tab in SplitTab("\(tab.item)") { Rectangle() } }
            }
            for _ in 0..<5 { driver.step() }
            let owner = try XCTUnwrap(tree.root?.first(type: SplitWorkspaceContract.nodeType))
            let arrangement = try XCTUnwrap(owner.value(SplitWorkspaceContract.arrangement.token)
                .flatMap(SplitWorkspaceArrangement.init(memberValue:)))
            guard case .branch(let columns) = arrangement.root, case .group(let left) = columns.children[0].content,
                  case .group(let right) = columns.children[1].content else { throw XCTSkip("two groups side by side") }
            let tab = try XCTUnwrap(owner.children.first { $0.id == left.tabs.first })
            let view = try XCTUnwrap((tab.native as? WinUIElement)?.view)
            XCTAssertTrue(view.carriesPart)
            XCTAssertFalse(view.hearing.contains(.drags), "no drag of its own press")
            // The press on the tab and the middle of the right panel, each in the window's content.
            let tabCorner = try XCTUnwrap((tab.native as? WinUIElement)?.windowCorner)
            let panel = try XCTUnwrap(owner.children.first { $0.id == right.frame }?.native as? WinUIElement)
            let panelCorner = try XCTUnwrap(panel.windowCorner), panelSize = try XCTUnwrap(panel.view?.placedFrame)
            let start = Point(x: tabCorner.x + 8, y: tabCorner.y + 8)
            let over = Point(x: panelCorner.x + panelSize.width / 2, y: panelCorner.y + panelSize.height / 2)
            let nowhere = Point(x: .nan, y: .nan)
            var writes: [Int] = []
            view.heardPart(.began, at: start, from: Point(x: 8, y: 8))
            view.heardPart(.changed, at: over, from: .zero)
            view.heardPart(.cancelled, at: nowhere, from: .zero)
            for _ in 0..<3 { driver.step() }
            writes.append(Int(layout.wrappedValue.revision - revision))
            view.heardPart(.began, at: start, from: Point(x: 8, y: 8))
            view.heardPart(.changed, at: over, from: .zero)
            view.heardPart(.ended, at: nowhere, from: .zero)
            for _ in 0..<3 { driver.step() }
            writes.append(Int(layout.wrappedValue.revision - revision))
            return (writes, layout.wrappedValue.tabs(in: right.node).map { "\($0.item)" })
        }
        XCTAssertEqual(writes, [0, 1], "taken away, nothing; let go where the workspace takes it, one write")
        XCTAssertEqual(rest, ["three", "one"], "the tab joins the other panel")
    }
}
