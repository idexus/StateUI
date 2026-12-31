// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIUIKit
import XCTest

/// A split button whose enablement a test turns.
private struct SplitPage: View {
    let enabled: State<Bool>

    var body: some View {
        Button("Save") {}.menu { Button("Save as") {} }.isEnabled(enabled.projectedValue)
    }
}

/// A split button's arrow, as UIKit's own hit test finds it.
@MainActor
final class UIKitSplitArrowTests: XCTestCase {
    /// A disabled split button's arrow opens no menu: a touch on it reaches no control - UIKit's own hit test - and
    /// a screen reader hears it dimmed with its button; enabled again, it is a button opening the menu.
    func testADisabledSplitButtonsArrowOpensNoMenu() throws {
        let enabled = State(wrappedValue: false)
        let host = UIKitRuntime.running(reducesMotion: false) { SplitPage(enabled: enabled) }
        defer { host.finish() }
        let button = try XCTUnwrap(host.views(UIKitButtonView.self).first)
        host.layOut()
        let arrow = try XCTUnwrap(button.subviews.lazy.compactMap { $0 as? UIButton }.first { $0.menu != nil })
        func touched() -> UIControl? {
            button.hitTest(CGPoint(x: button.bounds.maxX - 8, y: button.bounds.midY), with: nil) as? UIControl
        }

        XCTAssertNil(touched(), "disabled, a touch reaches nothing")
        XCTAssertTrue(arrow.accessibilityTraits.contains(.notEnabled), "and a screen reader hears its arrow dimmed")
        enabled.wrappedValue = true
        host.settle { touched() === arrow }
        XCTAssertTrue(touched() === arrow, "enabled, a touch reaches its arrow")
        XCTAssertFalse(arrow.accessibilityTraits.contains(.notEnabled))
    }

    /// A SCREEN READER REACHES A SPLIT'S MENU BY ITS ARROW: VoiceOver meets a split button by its words and, beside
    /// them, its arrow - a button of its own named by the platform's word for more; a split left out leaves its arrow
    /// out with it.
    /// Design: docs/design/platforms/uikit/controls.md#a-buttons-menu
    func testAScreenReaderReachesASplitsMenuByItsArrow() throws {
        let host = UIKitRuntime.running {
            VStack {
                Button("Save") {}.menu { Button("Save as") {} }
                Button("Hidden") {}.menu { Button("Gone") {} }.accessibilityPresence(.hidden)
            }
        }
        defer { host.finish() }
        host.layOut()
        let buttons = host.views(UIKitButtonView.self)
        // What VoiceOver meets of a view: the view where it is an element, else the elements it says it holds, else
        // those among its subviews - nothing where it hides them.
        func met(_ node: Any) -> [String] {
            guard let object = node as? NSObject, !object.accessibilityElementsHidden else { return [] }
            if let view = node as? UIView, view.isHidden { return [] }
            if object.isAccessibilityElement { return [object.accessibilityLabel ?? ""] }
            if let elements = object.accessibilityElements { return elements.flatMap(met) }
            return (node as? UIView)?.subviews.flatMap(met) ?? []
        }

        XCTAssertEqual(met(buttons[0]), ["Save", ButtonMenu.arrowWords(for: .arrow)], "the button, its arrow beside it")
        XCTAssertEqual(met(buttons[1]), [], "a split left out, its arrow with it")
    }
}
