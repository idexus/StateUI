// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
import XCTest

@MainActor
final class AppKitContextMenuTests: XCTestCase {
    @MainActor
    func testAViewOwnsItsNativeNestedContextMenuAndDispatchesTheChosenItem() throws {
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false)
        defer { host.finish() }

        var duplicate = HostPatch(id: .named("duplicate"), type: .menuItem)
        duplicate.properties[.text] = .string("Duplicate")
        duplicate.events = .replace([.clicked: 40])
        let separator = HostPatch(id: .named("separator"), type: .menuSeparator)
        var top = HostPatch(id: .named("top"), type: .menuItem)
        top.properties[.text] = .string("To the top")
        var move = HostPatch(id: .named("move"), type: .menu)
        move.properties[.text] = .string("Move")
        move.children = .arranged([top])
        var menu = HostPatch(id: .named("context"), type: .contextMenu)
        menu.children = .arranged([duplicate, separator, move])
        var label = HostPatch(id: .named("row"), type: .text)
        label.properties[.text] = .string("Alpha")
        label.children = .arranged([menu])

        host.applyForTesting(tree(label))

        let native = try XCTUnwrap(host.viewForTesting(id: .named("row")))
        let context = try XCTUnwrap(native.menu)
        XCTAssertEqual(context.items.map(\.title), ["Duplicate", "", "Move"])
        XCTAssertEqual(context.items.last?.submenu?.items.map(\.title), ["To the top"])

        context.performActionForItem(at: 0)
    }

    /// A disabled view's context menu opens on a Mac as macOS opens every menu of a disabled control: each entry
    /// dimmed, nothing in it able to act.
    @MainActor
    func testADisabledViewsContextMenuHoldsOnlyDimmedEntries() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }

        var copy = HostPatch(id: .named("copy"), type: .menuItem)
        copy.properties[.text] = .string("Copy")
        copy.events = .replace([.clicked: 41])
        var menu = HostPatch(id: .named("context"), type: .contextMenu)
        menu.children = .arranged([copy])
        var label = HostPatch(id: .named("row"), type: .text)
        label.properties[.text] = .string("Alpha")
        label.properties[.isEnabled] = .bool(false)
        label.children = .arranged([menu])

        host.applyForTesting(tree(label))

        let context = try XCTUnwrap(try XCTUnwrap(host.viewForTesting(id: .named("row"))).menu)
        XCTAssertEqual(context.items.map(\.title), ["Copy"])
        XCTAssertEqual(context.items.map(\.isEnabled), [false], "dimmed")
    }

    @MainActor
    func testSparseMenuChangesKeepItsNativeOwnerAndRemovalDetachesIt() throws {
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false)
        defer { host.finish() }

        var originalItem = HostPatch(id: .named("item"), type: .menuItem)
        originalItem.properties[.text] = .string("Rename")
        originalItem.events = .replace([.clicked: 50])
        var originalMenu = HostPatch(id: .named("context"), type: .contextMenu)
        originalMenu.children = .arranged([originalItem])
        var originalLabel = HostPatch(id: .named("row"), type: .text)
        originalLabel.children = .arranged([originalMenu])
        host.applyForTesting(tree(originalLabel))

        let native = try XCTUnwrap(host.viewForTesting(id: .named("row")))
        let nativeMenu = try XCTUnwrap(native.menu)
        let nativeItem = try XCTUnwrap(nativeMenu.items.first)

        var changedItem = HostPatch(id: .named("item"), type: .menuItem)
        changedItem.properties[.text] = .string("Remove")
        changedItem.events = .replace([.clicked: 51])
        var changedMenu = HostPatch(id: .named("context"), type: .contextMenu)
        changedMenu.children = .changed([changedItem])
        var changedLabel = HostPatch(id: .named("row"), type: .text)
        changedLabel.children = .changed([changedMenu])
        host.applyForTesting(changedTree(changedLabel))

        XCTAssertTrue(native.menu === nativeMenu)
        XCTAssertTrue(native.menu?.items.first === nativeItem)
        XCTAssertEqual(nativeItem.title, "Remove")
        nativeMenu.performActionForItem(at: 0)

        var withoutMenu = HostPatch(id: .named("row"), type: .text)
        withoutMenu.children = .arranged([])
        host.applyForTesting(changedTree(withoutMenu))
        XCTAssertNil(native.menu)
    }

    /// An entry shows its icon at a glyph's height, can be disabled, is drawn
    /// as destructive when it is one, and carries its accessibility
    /// identifier; a menu is disabled as a whole.
    @MainActor
    func testAnEntrysIconStateAndIdentifierReachItsNativeItem() throws {
        let host = testRuntime(resourceDirectory: TestPictures.directory, presentsWindows: false)
        defer { host.finish() }
        var delete = HostPatch(id: .named("delete"), type: .menuItem)
        delete.properties = [
            .text: .string("Delete"),
            .icon: .string("trash.png"),
            .isEnabled: .bool(false),
            ActionElementContract.role.token: ActionRole.destructive.memberValue,
            .accessibilityIdentifier: .string("menu.delete"),
        ]
        var top = HostPatch(id: .named("top"), type: .menuItem)
        top.properties[.text] = .string("To the top")
        var move = HostPatch(id: .named("move"), type: .menu)
        move.properties = [.text: .string("Move"), .isEnabled: .bool(false)]
        move.children = .arranged([top])
        var menu = HostPatch(id: .named("context"), type: .contextMenu)
        menu.children = .arranged([delete, move])
        var label = HostPatch(id: .named("row"), type: .text)
        label.properties[.text] = .string("Alpha")
        label.children = .arranged([menu])

        host.applyForTesting(tree(label))

        let items = try XCTUnwrap(host.viewForTesting(id: .named("row"))?.menu).items
        XCTAssertEqual(items.map(\.title), ["Delete", "Move"])
        guard items.count == 2 else { return }
        XCTAssertEqual(items[0].image?.size.height, NSImage.glyphHeight, "a picture at a menu's glyph height")
        XCTAssertFalse(items[0].isEnabled)
        XCTAssertEqual(
            items[0].attributedTitle?.attribute(.foregroundColor, at: 0, effectiveRange: nil)
                as? NSColor,
            .systemRed)
        XCTAssertEqual(items[0].accessibilityIdentifier(), "menu.delete")
        XCTAssertFalse(items[1].isEnabled)
    }
}

#endif
