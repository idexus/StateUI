// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
import CStateUIWinUI
@_spi(Host) import StateUIHost
@testable import StateUIWinUI
@testable import StateUIWinUIDriver
import XCTest

final class WinUIScopedEditorTests: XCTestCase {
    func testMovingAnEditorIntoAnEarlierPaneMovesItsXAMLChild() throws {
        try onUIThread {
            let left = State(wrappedValue: false)
            let draft = State(wrappedValue: "Studio document")
            let host = WinUIRuntime.running(reducesMotion: true) {
                SplitView(.horizontal) {
                    Grid {
                        if left.wrappedValue { TextEditor(draft.projectedValue).id("opening") }
                    }.id("left")
                    Grid {
                        if !left.wrappedValue { TextEditor(draft.projectedValue).id("opening") }
                    }.id("right")
                }
                .identityScope(keeping: ["opening"])
            }
            defer { host.finish() }
            host.layOut()
            let editor = try XCTUnwrap(host.views(WinUITextEditorView.self).first)
            let a = try XCTUnwrap((host.runtime.tree.root?.first(id: .named("left"))?.native as? WinUIElement)?.view)
            let b = try XCTUnwrap((host.runtime.tree.root?.first(id: .named("right"))?.native as? WinUIElement)?.view)
            XCTAssertNotNil(b.drawnPlace(of: editor))
            XCTAssertTrue(stateui_winui_focus(editor.handle, true))
            for (position, destination, previous) in [(true, a, b), (false, b, a)] {
                left.wrappedValue = position
                host.settle { destination.drawnPlace(of: editor) != nil }
                XCTAssertNotNil(destination.drawnPlace(of: editor))
                XCTAssertNil(previous.drawnPlace(of: editor))
                XCTAssertTrue(stateui_winui_focused(editor.handle))
                XCTAssertTrue(host.views(WinUITextEditorView.self).first === editor)
            }
        }
    }
}
