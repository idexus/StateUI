// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit

@MainActor
final class AppKitSplitTests: XCTestCase {
    func testAShrinkingPaneLeavesNoScrollOffsetWhenItsChildFits() throws {
        var time = 0.0
        let width = State(wrappedValue: 64.0)
        var reported: Double?
        let host = AppKitRuntime.running(clock: { time }) {
            VStack {
                SplitView(.horizontal) {
                    Toggle("Toggle", isOn: false).kind(.checkbox).splitLength(.fixed(width.wrappedValue))
                    Rectangle().id("second").samples(\.layoutFrame) { reported = $0.x }
                }.dividerThickness(8).width(200).height(80)
            }
        }
        defer { host.finish() }
        let content = try XCTUnwrap(host.windowsForTesting.first?.window?.contentView)
        let child = try XCTUnwrap(host.viewForTesting(id: .named("second")))
        let pane = try XCTUnwrap(child.enclosingScrollView)
        func step(_ milliseconds: Double) {
            time += milliseconds
            host.runtime.pump.turn()
            host.displayFrameForTesting()
            content.layoutSubtreeIfNeeded()
        }
        step(16)
        XCTAssertEqual(pane.frame.width, 128)
        width.wrappedValue = 96
        step(16)
        step(64)
        XCTAssertGreaterThan(pane.frame.width, 96)
        XCTAssertLessThan(pane.frame.width, 128)
        var scroll = pane.contentView.bounds
        scroll.origin.x = 1
        pane.contentView.scroll(to: pane.contentView.constrainBoundsRect(scroll).origin)
        pane.reflectScrolledClipView(pane.contentView)
        step(1000)
        step(16)
        XCTAssertEqual(pane.frame.origin.x, 104)
        XCTAssertEqual(pane.documentView?.frame.width, 96)
        XCTAssertEqual(pane.contentView.bounds.minX, 0)
        XCTAssertEqual(reported, 104)
    }

    /// A press on a divider leaves the keyboard in the editor holding it, as AppKit's own split view does. The press
    /// goes to the divider's own handlers: a test process is never the application in front, whose key window alone
    /// hands a click on to a view - the walk proves the window's part.
    func testAPressOnADividerLeavesTheKeyboardWhereItStood() throws {
        let words = State(wrappedValue: "Words")
        let host = AppKitRuntime.running(reducesMotion: true) {
            VStack {
                TextEditor(words.projectedValue).id("editor").height(60)
                SplitView(.horizontal) { Rectangle(); Rectangle() }.dividerThickness(8).height(80)
            }
        }
        defer { host.finish() }
        host.runtime.pump.turn()
        let editor = try XCTUnwrap(host.viewForTesting(id: .named("editor")) as? AppKitTextEditorView)
        let window = try XCTUnwrap(editor.window)
        window.contentView?.layoutSubtreeIfNeeded()
        XCTAssertTrue(window.makeFirstResponder(editor.textView))
        let divider = try XCTUnwrap(host.nativeViews(AppKitSplitDivider.self).first)
        let point = divider.convert(NSPoint(x: divider.bounds.midX, y: divider.bounds.midY), to: nil)
        func event(_ type: NSEvent.EventType) throws -> NSEvent {
            try XCTUnwrap(NSEvent.mouseEvent(
                with: type, location: point, modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber,
                context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
        }
        divider.mouseDown(with: try event(.leftMouseDown))
        divider.mouseUp(with: try event(.leftMouseUp))
        XCTAssertIdentical(window.firstResponder, editor.textView, "the editor keeps the keyboard")

        // The window focuses the view under a press that accepts the first responder, so the divider refuses it
        // while a press is the event at hand, and takes it from the keyboard.
        func current(_ event: NSEvent) {
            NSApp.postEvent(event, atStart: true)
            _ = NSApp.nextEvent(matching: .any, until: .distantPast, inMode: .default, dequeue: true)
        }
        current(try event(.leftMouseDown))
        XCTAssertEqual(NSApp.currentEvent?.type, .leftMouseDown)
        XCTAssertFalse(divider.acceptsFirstResponder, "no first responder from a press")
        XCTAssertNotNil(divider.hitTest(divider.convert(NSPoint(x: divider.bounds.midX, y: divider.bounds.midY), to: divider.superview)),
                        "and it still hears the press")
        current(try XCTUnwrap(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber,
            context: nil, characters: "\t", charactersIgnoringModifiers: "\t", isARepeat: false, keyCode: 48)))
        XCTAssertTrue(divider.acceptsFirstResponder, "the keyboard reaches it")
    }

    func testAShrinkingOverflowKeepsTheRightToLeftReadingEdge() throws {
        let minimum = State(wrappedValue: 160.0)
        let host = AppKitRuntime.running(reducesMotion: true) {
            VStack {
                SplitView(.horizontal) {
                    Rectangle().width(minimum.wrappedValue).minimumWidth(minimum.wrappedValue).alignment(horizontal: .start)
                        .splitLength(.fixed(100)).id("page")
                    Rectangle()
                }.layoutDirection(.rightToLeft).width(240).height(80).id("split")
            }
        }
        defer { host.finish() }
        let layout = try XCTUnwrap(host.viewForTesting(id: .named("split")) as? AppKitSplitView)
        layout.frame = NSRect(x: 0, y: 0, width: 240, height: 80)
        layout.layoutSubtreeIfNeeded()
        let pane = try XCTUnwrap(host.viewForTesting(id: .named("page"))?.enclosingScrollView)
        XCTAssertEqual(pane.contentView.bounds.minX, 60, accuracy: 0.01)
        minimum.wrappedValue = 120
        host.runtime.pump.turn()
        layout.layoutSubtreeIfNeeded()
        let width = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("page"))?.number(VisualElementContract.minimumWidth.token))
        XCTAssertEqual(width, 120, accuracy: 0.01)
        XCTAssertEqual(pane.documentView?.frame.width ?? 0, 120, accuracy: 0.01)
        XCTAssertEqual(pane.contentView.bounds.minX, 20, accuracy: 0.01)
    }

    func testDisablingTheSplitDuringADragRestoresItsCommittedLayout() throws {
        let enabled = State(wrappedValue: true)
        let host = AppKitRuntime.running {
            SplitView(.horizontal) {
                Rectangle().id("first")
                Rectangle()
            }
            .width(206).height(60).isEnabled(enabled.wrappedValue).id("split")
        }
        defer { host.finish() }
        let owner = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("split")))
        let layout = try XCTUnwrap(host.viewForTesting(id: .named("split")) as? AppKitSplitView)
        layout.frame = NSRect(x: 0, y: 0, width: 206, height: 60)
        layout.layoutSubtreeIfNeeded()
        let divider = try XCTUnwrap(owner.first(type: SplitDividerContract.nodeType))
        let field = try XCTUnwrap(host.viewForTesting(id: .named("first")))
        XCTAssertTrue(divider.hear(.drag(.began, x: 0, y: 0, from: .zero), in: host.runtime))
        XCTAssertTrue(divider.hear(.drag(.changed, x: 20, y: 0, from: .zero), in: host.runtime))
        XCTAssertEqual(field.frame.width, 120, accuracy: 0.01)
        enabled.wrappedValue = false
        host.runtime.pump.turn()
        XCTAssertFalse(divider.hear(.drag(.ended, x: 20, y: 0, from: .zero), in: host.runtime))
        XCTAssertEqual(field.frame.width, 100, accuracy: 0.01)
        XCTAssertFalse(owner.splitPresentation?.isResizing == true)
    }

    /// A list in a pane the user drags shut stands with no room by the user's choice and says nothing; the same list
    /// in a pane that stands gave no word either.
    func testAListInAPaneDraggedShutSaysNothing() throws {
        final class Said: @unchecked Sendable { var words: [String] = [] }
        let heard = Said()
        Complaints.route(to: { if $0.code == .emptyViewport { heard.words.append($0.message) } })
        defer { Complaints.route(to: nil) }
        let host = AppKitRuntime.running(reducesMotion: true) {
            SplitView(.horizontal) {
                Grid { ItemsView(0..<5) { Text("Row \($0)") } }.id("first")
                Rectangle()
            }
            .width(206).height(160).id("split")
        }
        defer { host.finish() }
        let owner = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("split")))
        let layout = try XCTUnwrap(host.viewForTesting(id: .named("split")) as? AppKitSplitView)
        layout.frame = NSRect(x: 0, y: 0, width: 206, height: 160)
        let divider = try XCTUnwrap(owner.first(type: SplitDividerContract.nodeType))
        let first = try XCTUnwrap(host.viewForTesting(id: .named("first")))
        func settle() {
            for _ in 0..<10 {
                host.runtime.pump.turn()
                layout.layoutSubtreeIfNeeded()
                _ = host.runtime.frames.reportLaidOut()
            }
        }
        settle()
        XCTAssertGreaterThan(first.frame.width, 0)
        _ = divider.hear(.drag(.began, x: 0, y: 0, from: .zero), in: host.runtime)
        _ = divider.hear(.drag(.changed, x: -200, y: 0, from: .zero), in: host.runtime)
        _ = divider.hear(.drag(.ended, x: -200, y: 0, from: .zero), in: host.runtime)
        settle()
        XCTAssertEqual(first.frame.width, 0, "the pane dragged shut")
        XCTAssertEqual(heard.words, [], "the user's choice")
    }

    func testTheHandleResizesOnlyItsNeighborsAndAChangedAxisKeepsTheNativeField() throws {
        let axis = State(wrappedValue: Orientation.horizontal)
        let host = AppKitRuntime.running {
            SplitView(axis.wrappedValue) {
                TextField("Working copy").id("field")
                Surface(.teal).id("middle")
                Surface(.orange).id("end")
            }
            .dividerThickness(8)
            .width(916).height(200).id("split")
        }
        defer { host.finish() }
        let split = try XCTUnwrap(host.viewForTesting(id: .named("split")) as? AppKitSplitView)
        let field = try XCTUnwrap(host.viewForTesting(id: .named("field")))
        let middle = try XCTUnwrap(host.viewForTesting(id: .named("middle")))
        let last = try XCTUnwrap(host.viewForTesting(id: .named("end")))
        split.frame = NSRect(x: 0, y: 0, width: 916, height: 200)
        split.layoutSubtreeIfNeeded()
        let element = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("split")))
        let divider = try XCTUnwrap(element.first(type: SplitDividerContract.nodeType))
        let handle = try XCTUnwrap(divider.native as? AppKitElement)
        XCTAssertTrue(handle.view is AppKitSplitDivider)
        XCTAssertEqual(field.frame.width, 300, accuracy: 0.01)
        XCTAssertEqual(last.frame.width, 300, accuracy: 0.01)
        XCTAssertTrue(divider.hear(.drag(.began, x: 0, y: 0, from: .zero), in: host.runtime))
        XCTAssertTrue(divider.hear(.drag(.changed, x: 40, y: 0, from: .zero), in: host.runtime))
        XCTAssertEqual(field.frame.width, 340, accuracy: 0.01)
        XCTAssertEqual(middle.frame.width, 260, accuracy: 0.01)
        XCTAssertEqual(last.frame.width, 300, accuracy: 0.01)
        XCTAssertTrue(divider.hear(.drag(.ended, x: 40, y: 0, from: .zero), in: host.runtime))
        axis.wrappedValue = .vertical
        host.runtime.pump.turn()
        split.layoutSubtreeIfNeeded()
        XCTAssertIdentical(host.viewForTesting(id: .named("field")), field)
        axis.wrappedValue = .horizontal
        host.runtime.pump.turn()
        split.layoutSubtreeIfNeeded()
        XCTAssertEqual(field.frame.width, 340, accuracy: 0.01)
    }

    func testAChildLargerThanItsFixedSlotCanScrollWithinIt() throws {
        let host = AppKitRuntime.running {
            SplitView(.horizontal) {
                Text("Wide").minimumWidth(140).splitLength(.fixed(100)).id("wide")
                Text("Neighbor").id("next")
            }
            .dividerThickness(8).width(500).height(100).id("split")
        }
        defer { host.finish() }
        let split = try XCTUnwrap(host.viewForTesting(id: .named("split")) as? AppKitSplitView)
        split.frame = NSRect(x: 0, y: 0, width: 500, height: 100)
        split.layoutSubtreeIfNeeded()
        let wide = try XCTUnwrap(host.viewForTesting(id: .named("wide")))
        let pane = try XCTUnwrap(wide.enclosingScrollView)
        XCTAssertEqual(pane.frame.width, 100, accuracy: 0.01)
        XCTAssertEqual(wide.frame.width, 140, accuracy: 0.01)
        XCTAssertTrue(pane.hasHorizontalScroller)
        let neighbor = try XCTUnwrap(host.viewForTesting(id: .named("next"))?.enclosingScrollView)
        XCTAssertEqual(neighbor.frame.minX, 108, accuracy: 0.01)
    }
}
#endif
