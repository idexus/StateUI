// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// An element's life in the mounted tree: active, exiting, released. What a view that left tells late - its
/// toolkit's callback already on its way - has no effect, and leaving is two steps each said once.
/// Design: docs/design/host/tree.md#leaving
@MainActor
final class PresentationLifetimeTests: XCTestCase {
    /// A toolkit recording the addresses it opened and the elements it handed the keyboard.
    private final class Presenting: RuntimeToolkit {
        var opened: [String] = []
        var focused: [ElementID] = []
        func presentRendered(touchedChrome: Bool) {}
        func presentFrame(movedChrome: Bool) {}
        func perform(_ call: HostActCall) {}
        func open(link address: String) { opened.append(address) }
        func turn(_ toggle: MountedElement) {}
        func focus(_ element: MountedElement) { focused.append(element.id) }
    }

    /// A stack of a link, a field whose return hands the keyboard on, and the field after it.
    private func mounted(_ runtime: HostRuntime) -> (link: MountedElement, field: MountedElement) {
        var root = HostPatch(id: .named("root"), type: .stack)
        var link = HostPatch(id: .named("link"), type: .button)
        link.properties = [
            ButtonContract.address.token: .string("https://www.swift.org"), .text: .string("Swift"),
            ButtonContract.kind.token: ButtonKind.link.memberValue,
        ]
        var first = HostPatch(id: .named("first"), type: .textField)
        first.properties = [.submitLabel: SubmitLabel.next.memberValue]
        let second = HostPatch(id: .named("second"), type: .textField)
        root.children = .arranged([link, first, second])
        runtime.tree.apply(root, complete: true)
        return (runtime.tree.root!.first(id: .named("link"))!, runtime.tree.root!.first(id: .named("first"))!)
    }

    /// A VIEW THAT LEFT OPENS NO LINK AND MOVES NO FOCUS, though its toolkit tells it a click or a return late: the
    /// host's own answer to either is the element's while it is active, and nobody's after.
    func testAViewThatLeftOpensNoLinkAndMovesNoFocus() {
        let (runtime, toolkit) = (HostRuntime.still(), Presenting())
        runtime.toolkit = toolkit
        let (link, field) = mounted(runtime)

        link.send(.clicked, [], in: runtime)
        field.send(.submitted, [], in: runtime)
        XCTAssertEqual(toolkit.opened, ["https://www.swift.org"], "active: its address opens")
        XCTAssertEqual(toolkit.focused, [.named("second")], "and its return hands the keyboard on")

        runtime.tree.root?.leave()
        link.send(.clicked, [], in: runtime)
        field.send(.submitted, [], in: runtime)

        XCTAssertEqual(toolkit.opened.count, 1, "left: nothing opens")
        XCTAssertEqual(toolkit.focused.count, 1, "and no focus moves")
    }

    /// A VIEW DEACTIVATED HEARS NO INPUT AND REPORTS NOTHING, before its presentation is released: exiting is
    /// already out of the application's reach.
    func testAViewDeactivatedHearsAndReportsNothing() throws {
        let runtime = HostRuntime.still()
        let (link, _) = mounted(runtime)
        let size = Size(width: 80, height: 20)

        link.deactivate()

        XCTAssertEqual(link.lifecycle, .exiting)
        XCTAssertFalse(link.hear(.press(.began, at: Point(x: 5, y: 5), size: size, byFinger: false), in: runtime))
        XCTAssertFalse(link.hear(.hand(.began, moved: .zero, velocity: nil), in: runtime))
        link.reportFrame([0, 0, 80, 20, 0, 0, 0, 0], in: runtime)
        XCTAssertNil(link.laidOutRoom, "a frame it says late is nobody's")
    }

    /// LEAVING IS TWO STEPS, EACH SAID ONCE: the whole subtree is exiting before any of it is let go, a second
    /// deactivation tells a native half nothing more, and a release ends the life of everything under it.
    func testLeavingIsTwoStepsEachSaidOnce() throws {
        let runtime = HostRuntime.still()
        let (link, field) = mounted(runtime)
        let root = try XCTUnwrap(runtime.tree.root)
        let natives = [root, link, field].compactMap { $0.native as? NoView }
        XCTAssertEqual(natives.count, 3)

        root.deactivate()
        XCTAssertEqual([root.lifecycle, link.lifecycle, field.lifecycle], [.exiting, .exiting, .exiting])
        root.deactivate()
        link.deactivate()
        XCTAssertEqual(natives.map(\.deactivated), [1, 1, 1], "once each")

        root.release()
        root.release()
        XCTAssertEqual([root.lifecycle, link.lifecycle, field.lifecycle], [.released, .released, .released])
        XCTAssertEqual(natives.map(\.deactivated), [1, 1, 1])
    }

    /// A VIEW DROPPED FROM ITS PARENT IS RELEASED IN THE SAME TRANSACTION: no exit is kept, so it is deactivated
    /// and released at once.
    func testAViewDroppedIsReleasedAtOnce() throws {
        let runtime = HostRuntime.still()
        let (link, field) = mounted(runtime)

        var root = HostPatch(id: .named("root"), type: .stack)
        root.children = .arranged([HostPatch(id: .named("first"), type: .textField)])
        runtime.tree.apply(root, complete: false)

        XCTAssertEqual(link.lifecycle, .released, "dropped: its life over")
        XCTAssertEqual(field.lifecycle, .active, "kept: as it was")
    }

    /// A LIST KEPT AS IT LEAVES TELLS THE APPLICATION NO VISIBLE ITEMS: a presentation pass after it left calls no
    /// observer of the screen it was on.
    func testAListKeptAsItLeavesReportsNoVisibleItems() throws {
        var reports: [[Int]] = []
        Renderer.shared.setApplication(OneWindowApplication {
            ItemsView([1]) { _ in Text("One") }.onVisibleItemsChanged { reports.append($0) }
        })
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let list = try XCTUnwrap(runtime.tree.root?.first(type: .itemsView))
        let cells = ItemHolders(list, in: runtime)
        cells.takeEntries()
        let view = try XCTUnwrap(list.native as? NoView)
        list.deactivate(kept: true)
        defer { list.release() }

        view.frame = [0, 0, 100, 100, 0, 0, 0, 0]
        withExtendedLifetime(cells) { runtime.tree.reportFrameSets() }

        XCTAssertEqual(list.lifecycle, .exiting)
        XCTAssertEqual(reports, [], "the list left: its observer is nobody's")
        XCTAssertFalse(runtime.tree.frameCollectors.contains(list.mount), "nothing collects for a view that left")
    }

    /// A VIEW KEPT AS IT LEAVES TELLS THE APPLICATION NO FRAMES: its frame set's handler, heard while it stood, hears
    /// nothing after, though what it holds moved.
    func testAnOwnerKeptAsItLeavesReportsNoFrames() throws {
        var sets: [FrameSet<String>] = []
        Renderer.shared.setApplication(OneWindowApplication {
            VStack { Text("A").frameKey("a") }.onFramesChanged(for: String.self) { sets.append($0) }.id("owner")
        })
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let owner = try XCTUnwrap(runtime.tree.root?.first(id: .named("owner")))
        let text = try XCTUnwrap(owner.first(type: .text))
        try XCTUnwrap(owner.native as? NoView).frame = [0, 0, 100, 100, 0, 0, 0, 0]
        let held = try XCTUnwrap(text.native as? NoView)
        held.frame = [0, 0, 50, 20, 0, 0, 0, 0]
        runtime.tree.reportFrameSets()
        XCTAssertEqual(sets.count, 1, "the owner standing hears where its key stands")

        owner.deactivate(kept: true)
        defer { owner.release() }
        held.frame = [0, 0, 50, 20, 0, 0, 10, 10]
        runtime.tree.reportFrameSets()

        XCTAssertEqual(sets.count, 1, "the owner left: its handler is nobody's")
    }
}
