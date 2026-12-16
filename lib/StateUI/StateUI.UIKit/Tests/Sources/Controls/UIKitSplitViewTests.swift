// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
import XCTest
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIUIKit

@MainActor
final class UIKitSplitViewTests: XCTestCase {
    /// A finger on a divider leaves the keyboard with the field holding it, as a platform's own split view does: the
    /// keyboard stays up and the words typed next land in the field.
    func testAFingerOnADividerLeavesTheKeyboardWhereItStood() throws {
        let words = State(wrappedValue: "")
        let host = UIKitRuntime.running(reducesMotion: true) {
            VStack {
                TextField(words.projectedValue).id("field")
                SplitView(.horizontal) { Rectangle(); Rectangle() }.dividerThickness(8).height(80)
            }
        }
        defer { host.finish() }
        let field = try XCTUnwrap(host.views(UITextField.self).first)
        XCTAssertTrue(field.becomeFirstResponder())
        let handle = try XCTUnwrap(host.views(UIKitSplitDivider.self).first)
        handle.touchesBegan([], with: nil)
        handle.touchesEnded([], with: nil)
        XCTAssertTrue(field.isFirstResponder, "the field keeps the keyboard")
        XCTAssertFalse(handle.isFirstResponder)
    }

    func testDraggingADividerTakesPriorityOverItsEnclosingScrollViews() throws {
        let host = UIKitRuntime.running(reducesMotion: true) {
            ScrollView {
                VStack {
                    SplitView(.vertical) {
                        Rectangle()
                        Rectangle()
                    }.height(200)
                    Rectangle().height(600).onPanUpdated { _ in }.id("content")
                }
            }.height(300)
        }
        defer { host.finish() }
        let handle = try XCTUnwrap(host.views(UIKitSplitDivider.self).first)
        let pan = try XCTUnwrap(handle.gestureRecognizers?.compactMap { $0 as? UIPanGestureRecognizer }.first)
        let delegate = try XCTUnwrap(pan.delegate)
        let page = try XCTUnwrap(host.views(UIKitScrollView.self).first?.scroller)
        let splitDocument = try XCTUnwrap(handle.superview as? UIScrollView)
        for scroller in [splitDocument, page] {
            XCTAssertEqual(delegate.gestureRecognizer?(pan, shouldBeRequiredToFailBy: scroller.panGestureRecognizer), true)
            XCTAssertEqual(delegate.gestureRecognizer?(pan, shouldRecognizeSimultaneouslyWith: scroller.panGestureRecognizer), false)
        }
        let unrelated = UIScrollView()
        XCTAssertNotEqual(delegate.gestureRecognizer?(pan, shouldBeRequiredToFailBy: unrelated.panGestureRecognizer), true)
        let content = try XCTUnwrap((host.runtime.tree.root?.first(id: .named("content"))?.native as? UIKitElement)?.view)
        let contentPan = try XCTUnwrap(content.gestureRecognizers?.compactMap { $0 as? UIPanGestureRecognizer }.first)
        XCTAssertNotEqual(contentPan.delegate?.gestureRecognizer?(contentPan, shouldBeRequiredToFailBy: page.panGestureRecognizer), true)
    }

    func testScrollingInsideAFixedPaneReportsTheChildsNewPosition() throws {
        var left: Double?
        let host = UIKitRuntime.running(reducesMotion: true) {
            VStack {
                SplitView(.horizontal) {
                    Rectangle().minimumWidth(160).splitLength(.fixed(100))
                        .alignment(horizontal: .start)
                        .onEvent(ViewContract.layoutFrameChanged) { left = $0.first }
                        .id("wide")
                    Rectangle()
                }.width(240).height(80)
            }
        }
        defer { host.finish() }
        host.settle { left == 0 }
        let child = try XCTUnwrap((host.runtime.tree.root?.first(id: .named("wide"))?.native as? UIKitElement)?.view)
        let pane = try XCTUnwrap(child.superview as? UIScrollView)
        pane.setContentOffset(CGPoint(x: 45, y: 0), animated: false)
        host.settle { left == -45 }
        XCTAssertEqual(left, -45)
    }

    func testAnAccessibleDividerResizesTheSameFieldAndTheFixedPanelScrollsLocally() throws {
        let axis = State(wrappedValue: Orientation.horizontal)
        let host = UIKitRuntime.running(reducesMotion: true) {
            VStack {
                SplitView(axis.wrappedValue) {
                    TextField("Draft").id("editor")
                    Rectangle()
                    Rectangle().minimumWidth(140).splitLength(.fixed(100)).id("wide")
                }
                .width(316).height(160).dividerThickness(8)
            }
        }
        defer { host.finish() }
        func nativeView(_ id: String) -> UIView? {
            (host.runtime.tree.root?.first(id: .named(id))?.native as? UIKitElement)?.view
        }
        let field = try XCTUnwrap(nativeView("editor"))
        let wide = try XCTUnwrap(nativeView("wide"))
        let divider = try XCTUnwrap(host.views(UIKitSplitDivider.self).first)
        let pane = try XCTUnwrap(wide.superview as? UIScrollView)
        let editorPane = try XCTUnwrap(field.superview)
        host.settle { field.bounds.width == 100 }
        XCTAssertEqual(field.bounds.width, 100, accuracy: 0.01)
        XCTAssertTrue(divider.accessibilityTraits.contains(.adjustable))
        divider.accessibilityIncrement()
        host.settle { abs(field.bounds.width - 108) < 0.01 }
        XCTAssertEqual(field.bounds.width, 108, accuracy: 0.01)
        XCTAssertEqual(pane.bounds.width, 100, accuracy: 0.01)
        XCTAssertEqual(pane.contentSize.width, 140, accuracy: 0.01)
        axis.wrappedValue = .vertical
        host.settle { field.bounds.width > 200 }
        XCTAssertIdentical(field.superview, editorPane)
        axis.wrappedValue = .horizontal
        host.settle { abs(field.bounds.width - 108) < 0.01 }
        XCTAssertIdentical(nativeView("editor"), field)
        XCTAssertEqual(field.bounds.width, 108, accuracy: 0.01)
    }
}
