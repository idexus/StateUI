// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// How every host takes a menu's entry chosen: a setting's turns the other way from how it stands, one that acts is
/// clicked.
@MainActor
final class MenuChoiceTests: XCTestCase {
    func testAnEntryChosenTurnsTheOtherWayFromHowItStands() throws {
        let runtime = HostRuntime.still()
        func entry(_ id: String, _ type: NodeType, on: Bool?) -> HostPatch {
            var entry = HostPatch(id: .named(id), type: type)
            if let on { entry.properties = [.isOn: .bool(on)] }
            return entry
        }
        var menu = HostPatch(id: .named("menu"), type: .contextMenu)
        menu.children = .arranged([
            entry("checked", .menuToggle, on: true), entry("unchecked", .menuToggle, on: false),
            entry("plain", .menuItem, on: nil),
        ])
        var root = HostPatch(id: .named("root"), type: .text)
        root.children = .arranged([menu])
        runtime.tree.apply(root, complete: true)
        let entries = try XCTUnwrap(runtime.tree.root?.first(id: .named("menu")))

        XCTAssertEqual(entries.first(id: .named("checked"))?.turnsWhenChosen, false)
        XCTAssertEqual(entries.first(id: .named("unchecked"))?.turnsWhenChosen, true)
        XCTAssertNil(entries.first(id: .named("plain"))?.turnsWhenChosen, "an entry that acts is clicked")
        XCTAssertEqual(MenuEntry.entries(of: entries).map(\.isOn), [true, false, nil])
    }

    /// A setting - a bar's, a menu's - shows its `off:` picture while it stands off or rests unwritten, in a bar's
    /// overflow too, and its icon while on or where it gives no other; one picture stands out as on, two say it.
    func testASettingShowsItsOffPictureWhileOff() throws {
        func toggle(_ id: String, _ type: NodeType, on: Bool?, offIcon: Bool) -> HostPatch {
            var toggle = HostPatch(id: .named(id), type: type)
            toggle.properties = [.icon: .string("on.png")]
            if let on { toggle.properties[.isOn] = .bool(on) }
            if offIcon { toggle.properties[.offIcon] = .string("off.png") }
            return toggle
        }
        for (type, holder, root) in [
            (NodeType.toolbarToggle, NodeType.toolbarGroup, NodeType.page), (.menuToggle, .contextMenu, .text),
        ] {
            let runtime = HostRuntime.still()
            var group = HostPatch(id: .named("holder"), type: holder)
            group.children = .arranged([
                toggle("two on", type, on: true, offIcon: true), toggle("two off", type, on: false, offIcon: true),
                toggle("two resting", type, on: nil, offIcon: true), toggle("one on", type, on: true, offIcon: false),
                toggle("one off", type, on: false, offIcon: false),
            ])
            var top = HostPatch(id: .named("root"), type: root)
            top.children = .arranged([group])
            runtime.tree.apply(top, complete: true)
            let items = try XCTUnwrap(runtime.tree.root?.first(id: .named("holder"))).children

            XCTAssertEqual(items.map(\.turnsWhenChosen), [false, true, true, false, true], "\(type)")
            XCTAssertEqual(
                items.map { MenuEntry.entry(of: $0).icon },
                [.file("on.png"), .file("off.png"), .file("off.png"), .file("on.png"), .file("on.png")], "\(type)")
            XCTAssertEqual(items.map(\.itemPicture), items.map { MenuEntry.entry(of: $0).icon }, "\(type)")
            XCTAssertEqual(items.map(\.standsOutAsOn), [false, false, false, true, false], "\(type)")
        }
    }

    /// An entry carries the shortcut its item states, for a host to show beside its words; a submenu and a line carry
    /// none.
    func testAnEntryCarriesItsItemsShortcut() throws {
        let runtime = HostRuntime.still()
        var save = HostPatch(id: .named("save"), type: .menuItem)
        save.properties = [.keyboardShortcut: KeyboardShortcut("s", modifiers: [.primary, .shift]).memberValue]
        var menu = HostPatch(id: .named("menu"), type: .contextMenu)
        menu.children = .arranged([
            save, HostPatch(id: .named("line"), type: .menuSeparator),
            HostPatch(id: .named("plain"), type: .menuItem),
        ])
        var root = HostPatch(id: .named("root"), type: .text)
        root.children = .arranged([menu])
        runtime.tree.apply(root, complete: true)
        let entries = try XCTUnwrap(runtime.tree.root?.first(id: .named("menu")))

        XCTAssertEqual(
            MenuEntry.entries(of: entries).map(\.keyboardShortcut),
            [KeyboardShortcut("s", modifiers: [.primary, .shift]), nil, nil])
    }

    /// What an entry says changes with anything it shows - its check, its destructive mark, its picture, its words -
    /// and with the element it answers, which an entry standing in another's place with the same words does not.
    func testWhatAnEntrySaysIsAllItShowsAndTheElementItAnswers() throws {
        let runtime = HostRuntime.still()
        func tree(_ properties: [PropertyKey: MemberValue], id: String = "save") -> [MenuEntry.Said] {
            var save = HostPatch(id: .named(id), type: .menuItem)
            save.properties = [.text: .string("Save")].merging(properties) { $1 }
            var menu = HostPatch(id: .named("menu"), type: .contextMenu)
            menu.children = .arranged([save])
            var root = HostPatch(id: .named("root"), type: .text)
            root.children = .arranged([menu])
            runtime.tree.apply(root, complete: true)
            return MenuEntry.entries(of: runtime.tree.root!.first(id: .named("menu"))!).map(\.said)
        }
        let plain = tree([:])

        XCTAssertEqual(tree([:]), plain, "the same entry says the same")
        XCTAssertNotEqual(tree([.isOn: .bool(true)]), plain, "checked")
        XCTAssertNotEqual(tree([ActionElementContract.role.token: ActionRole.destructive.memberValue]), plain, "marked destructive")
        XCTAssertNotEqual(tree([.icon: .string("save.png")]), plain, "with a picture")
        XCTAssertNotEqual(tree([.text: .string("Keep")]), plain, "in other words")
        _ = tree([:])
        XCTAssertNotEqual(tree([:], id: "keep"), plain, "the same words answering another element")
    }

    /// A setting with an off picture and none to stand for shows the picture where it has one, and stands out as on where it
    /// has none: nothing else says it is on.
    func testASettingWithAnOffPictureAloneStillShowsItsState() throws {
        let runtime = HostRuntime.still()
        var group = HostPatch(id: .named("holder"), type: .toolbarGroup)
        group.children = .arranged([true, false].map { on in
            var toggle = HostPatch(id: .named("\(on)"), type: .toolbarToggle)
            toggle.properties = [.text: .string("Lock"), .isOn: .bool(on), .offIcon: .string("off.png")]
            return toggle
        })
        var page = HostPatch(id: .named("root"), type: .page)
        page.children = .arranged([group])
        runtime.tree.apply(page, complete: true)
        let items = try XCTUnwrap(runtime.tree.root?.first(id: .named("holder"))).children
        XCTAssertEqual(items.map(\.standsOutAsOn), [true, false], "marked where no picture says it is on")
        XCTAssertEqual(items.map(\.showsActionPicture), [false, true])
        XCTAssertEqual(items.map(\.showsActionWords), [true, false])
    }
}
