// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Observation
import XCTest
@_spi(Host) @testable import StateUI

/// A `Toggle` written in a menu or on a bar is the setting's entry there - the same patch the hosts are handed for
/// a `MenuToggle` or a `ToolbarToggle` - its value written once, before `.onToggled`, by a choice; what the context
/// cannot show is left out by name, and what it cannot honor keeps the item off.
@MainActor
final class ToggleInMenusAndBarsTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    /// The context menu a row holding `entries` is handed, as a patch.
    private func menu(_ entries: @escaping () -> MenuEntries) throws -> HostPatch {
        let patch = Renders().render(Text("Row").contextMenu(entries).node)
        return try XCTUnwrap(patch.children.first { $0.type == "ContextMenu" })
    }

    /// The bar a page holding `items` is handed, as patches of its groups.
    private func bar(_ items: @escaping () -> ToolbarContent) -> [HostPatch] {
        Renders().render(VStack { Text("Page").toolbar(.top, items) }.node)
            .subtree.filter { $0.type == ToolbarGroupContract.nodeType }
    }

    /// What two patches hold alike: each element's kind, who it is, its properties and the events it raises.
    private func shape(_ patch: HostPatch) -> String {
        "\(patch.type.name) \(patch.id) \(patch.properties.sorted { $0.key.name < $1.key.name }) "
            + "\((patch.events?.keys.map(\.name) ?? []).sorted()) [\(patch.children.map(shape).joined(separator: ", "))]"
    }

    func testAToggleInAMenuIsTheSameEntryAsAMenuToggle() throws {
        let ruler = State(wrappedValue: true)
        let pairs: [(MenuToggle, Toggle)] = [
            (MenuToggle("Ruler", isOn: true), Toggle("Ruler", isOn: true)),
            (MenuToggle("Ruler", isOn: ruler.projectedValue), Toggle("Ruler", isOn: ruler.projectedValue)),
            (MenuToggle("Ruler", isOn: ruler.projectedValue).onToggled { _ in }.isEnabled(false).id("ruler"),
             Toggle("Ruler", isOn: ruler.projectedValue).onToggled { _ in }.isEnabled(false).id("ruler")),
            (MenuToggle("Ruler", isOn: false).accessibilityIdentifier("ruler"),
             Toggle("Ruler", isOn: false).accessibilityIdentifier("ruler")),
        ]
        for (entry, toggle) in pairs {
            XCTAssertEqual(shape(try menu { MenuBuilder.buildExpression(toggle) }),
                           shape(try menu { MenuBuilder.buildExpression(entry) }))
        }
    }

    func testAToggleOnABarIsTheSameItemAsAToolbarToggle() {
        let ruler = State(wrappedValue: false)
        let pairs: [(ToolbarToggle, Toggle)] = [
            (ToolbarToggle("Ruler", isOn: true), Toggle("Ruler", isOn: true)),
            (ToolbarToggle("Ruler", isOn: ruler.projectedValue).onToggled { _ in }.id("ruler"),
             Toggle("Ruler", isOn: ruler.projectedValue).onToggled { _ in }.id("ruler")),
            (ToolbarToggle("Ruler", isOn: true).isEnabled(false), Toggle("Ruler", isOn: true).isEnabled(false)),
        ]
        for (item, toggle) in pairs {
            XCTAssertEqual(bar { ToolbarBuilder.buildExpression(toggle) }.map(shape),
                           bar { ToolbarBuilder.buildExpression(item) }.map(shape))
        }
        XCTAssertEqual(
            bar { ToolbarBuilder.buildExpression(Toggle("Ruler", isOn: true).placement(at: .overflow)) }.map(shape),
            bar { ToolbarBuilder.buildExpression(ToolbarToggle("Ruler", isOn: true).placement(at: .overflow)) }.map(shape),
            "placed alike")
    }

    /// A toggle's pictures - one both ways, or its icon while on and another while off - reach its menu's entry and
    /// its bar's item as they reach a `MenuToggle` and a `ToolbarToggle`, nothing left out.
    func testAToggleCarriesItsPicturesIntoAMenuAndOntoABar() throws {
        let one = Toggle("Ruler", isOn: true).setValue(IconElementContract.icon, "ruler.png")
        let two = Toggle("Ruler", isOn: true).setValue(IconElementContract.icon, "ruler_on.png")
            .setValue(ToggleElementContract.offIcon, "ruler.png")
        XCTAssertEqual(shape(try menu { MenuBuilder.buildExpression(one) }),
                       shape(try menu { MenuBuilder.buildExpression(MenuToggle("Ruler", isOn: true).icon("ruler.png")) }))
        XCTAssertEqual(
            shape(try menu { MenuBuilder.buildExpression(two) }),
            shape(try menu {
                MenuBuilder.buildExpression(MenuToggle("Ruler", isOn: true).icon("ruler_on.png").offIcon("ruler.png"))
            }))
        XCTAssertEqual(bar { ToolbarBuilder.buildExpression(one) }.map(shape),
                       bar { ToolbarBuilder.buildExpression(ToolbarToggle("Ruler", isOn: true).icon("ruler.png")) }.map(shape))
        XCTAssertEqual(
            bar { ToolbarBuilder.buildExpression(two) }.map(shape),
            bar {
                ToolbarBuilder.buildExpression(ToolbarToggle("Ruler", isOn: true).icon("ruler_on.png").offIcon("ruler.png"))
            }.map(shape))
        for target in [MenuToggleContract.self, ToolbarToggleContract.self] as [any ElementContract.Type] {
            let made = two.entry(on: Node(contract: target))
            XCTAssertEqual(made.leftOut, [], target.name)
            XCTAssertEqual(made.refusing, [], target.name)
        }

        let spelled = [
            (Toggle(isOn: true) { Label("Ruler", icon: "ruler.png") }, one),
            (Toggle(isOn: true) { Label("Ruler", icon: "ruler_on.png") }.offIcon("ruler.png"), two),
        ]
        for (toggle, written) in spelled {
            XCTAssertEqual(shape(try menu { MenuBuilder.buildExpression(toggle) }),
                           shape(try menu { MenuBuilder.buildExpression(written) }), "its modifiers write the members")
            XCTAssertEqual(bar { ToolbarBuilder.buildExpression(toggle) }.map(shape),
                           bar { ToolbarBuilder.buildExpression(written) }.map(shape))
        }
    }

    /// A toggle's keyboard shortcut reaches its menu's entry and its bar's item as it reaches a `MenuToggle` and a
    /// `ToolbarToggle`, nothing left out.
    func testAToggleCarriesItsShortcutIntoAMenuAndOntoABar() throws {
        let toggle = Toggle("Ruler", isOn: true).keyboardShortcut("r")
        XCTAssertEqual(shape(try menu { MenuBuilder.buildExpression(toggle) }),
                       shape(try menu { MenuBuilder.buildExpression(MenuToggle("Ruler", isOn: true).keyboardShortcut("r")) }))
        XCTAssertEqual(
            bar { ToolbarBuilder.buildExpression(toggle) }.map(shape),
            bar { ToolbarBuilder.buildExpression(ToolbarToggle("Ruler", isOn: true).keyboardShortcut("r")) }.map(shape))
        for target in [MenuToggleContract.self, ToolbarToggleContract.self] as [any ElementContract.Type] {
            let made = toggle.entry(on: Node(contract: target))
            XCTAssertEqual(made.leftOut, [], target.name)
            XCTAssertEqual(made.refusing, [], target.name)
        }
    }

    /// Which of a toggle's words and picture show reaches its bar's item as it reaches a `ToolbarToggle`; a menu's
    /// entry, which always shows its words, leaves it out by name.
    func testAToggleCarriesWhatItShowsOntoABarAndLeavesItOutOfAMenu() throws {
        let toggle = Toggle(isOn: true) { Label("Ruler", icon: "ruler.png") }.shows(.iconOnly)
        XCTAssertEqual(
            bar { ToolbarBuilder.buildExpression(toggle) }.map(shape),
            bar { ToolbarBuilder.buildExpression(ToolbarToggle("Ruler", isOn: true).icon("ruler.png").shows(.iconOnly)) }
                .map(shape))
        let entry = toggle.entry(on: Node(contract: MenuToggleContract.self))
        XCTAssertEqual(entry.leftOut, ["shows"])
        XCTAssertFalse(entry.refused)
    }

    /// What a toggle shows, from a state, takes on a bar the fate it takes on a button: one rule for both.
    func testWhatAToggleShowsFromAStateFaresOnABarAsAButtons() throws {
        let shown = State(wrappedValue: TextAndIconShown.iconOnly)
        let toggle = Toggle(isOn: true) { Label("Ruler", icon: "ruler.png") }.shows(shown.projectedValue)
            .entry(on: Node(contract: ToolbarToggleContract.self))
        let button = Button.entry(
            of: Button {} label: { Label("Ruler", icon: "ruler.png") }.shows(shown.projectedValue).node,
            on: Node(contract: ToolbarButtonContract.self))
        XCTAssertEqual(toggle.leftOut, button.leftOut)
        XCTAssertEqual(toggle.refused, button.refused)
        XCTAssertEqual(toggle.made.properties[TextAndIconElementContract.shows.token],
                       button.made.properties[TextAndIconElementContract.shows.token])
    }

    /// A choice writes the state once, before `.onToggled` runs; the application's write is shown and heard by
    /// nobody, and describes the entry alone again.
    func testAChoiceWritesTheStateOnceBeforeOnToggled() throws {
        let ruler = State(wrappedValue: false)
        var seen: [Bool] = []
        let renders = Renders()
        let tree = {
            Text("Row").contextMenu {
                Toggle("Ruler", isOn: ruler.projectedValue).onToggled { _ in seen.append(ruler.wrappedValue) }.id("ruler")
            }.node
        }
        let entry = try XCTUnwrap(renders.render(tree()).subtree.first { $0.id == .named("ruler") })
        XCTAssertEqual(entry.properties[ToggleElementContract.isOn.token], .bool(false))

        XCTAssertTrue(renders.fire(entry.events?[ToggleElementContract.toggled.token] ?? -1, with: [.bool(true)]))
        XCTAssertTrue(ruler.wrappedValue, "the choice wrote the state")
        XCTAssertEqual(seen, [true], "once, before the handler ran")
        let chosen = renders.revisit(changed: Renderer.shared.pendingChanges)
        XCTAssertEqual(chosen.subtree.first { $0.id == .named("ruler") }?.properties[ToggleElementContract.isOn.token],
                       .bool(true), "the entry stands checked")

        Renderer.shared.clearInvalidation()
        ruler.wrappedValue = false
        let again = renders.revisit(changed: Renderer.shared.pendingChanges)
        XCTAssertEqual(again.subtree.first { $0.id == .named("ruler") }?.properties[ToggleElementContract.isOn.token],
                       .bool(false), "the application's write shown")
        XCTAssertEqual(seen, [true], "and heard by nobody")
    }

    /// What a menu or a bar cannot show - a form, a tint - is left out by name; a handle keeps the item off.
    func testWhatTheContextCannotShowIsLeftOutAndAHandleKeepsItOff() throws {
        let toggle = Toggle("Ruler", isOn: true).kind(.checkbox).tint(.red)
        let entry = toggle.entry(on: Node(contract: MenuToggleContract.self))
        XCTAssertEqual(entry.leftOut, ["kind", "tint"])
        XCTAssertFalse(entry.refused)
        XCTAssertNil(entry.made.properties[ToggleContract.kind.token])

        let handled = Toggle("Ruler", isOn: true).control(Control<Toggle>())
        XCTAssertTrue(handled.entry(on: Node(contract: MenuToggleContract.self)).refused)
        XCTAssertEqual(try menu { MenuBuilder.buildExpression(handled) }.children.count, 0, "it stands in no menu")
        XCTAssertTrue(bar { ToolbarBuilder.buildExpression(handled) }.isEmpty, "and on no bar")
    }

    /// Every member a `Toggle` can write is the entry's, left out or keeping it off - one of the three - in a menu
    /// and on a bar alike; its words and value are its own, being shown as a value is honored, and where its picture
    /// stands on a page is passed by in silence.
    func testEveryMemberAToggleWritesHasOneFate() {
        let own: Set<PropertyKey> = [TextElementContract.text.token, ToggleElementContract.isOn.token]
        for target in [MenuToggleContract.self, ToolbarToggleContract.self] as [any ElementContract.Type] {
            for contract in ToggleContract.worn {
                for case let member as any PropertyMember in contract.members {
                    let key = PropertyKey("\(contract.name).\(member.name)")
                    var toggle = Toggle("Ruler", isOn: true)
                    toggle.node.properties[key] = .bool(true)
                    let made = toggle.entry(on: Node(contract: target))
                    let fates = [
                        made.made.properties[key] != nil && !own.contains(key), made.leftOut.contains(member.name),
                        made.refusing.contains(member.name),
                    ].filter { $0 }.count
                    let honored = key == VisualElementContract.isVisible.token || own.contains(key)
                    let silent = ProjectionRules.pageLook.contains(key)
                    XCTAssertEqual(fates, honored || silent ? 0 : 1, "\(target.name): \(key.name)")
                }
            }
        }
    }

    /// Being enabled by a state and words from one are read as the entry is described, in a menu and on a bar - the
    /// host is handed values, never a state an entry cannot follow - and a write describes it alone again.
    func testAStateTheEntryFollowsIsReadAsItIsDescribed() throws {
        let enabled = State(wrappedValue: true)
        let label = State(wrappedValue: "Ruler")
        let isEnabled = EnabledElementContract.isEnabled.token
        let toggle = { () -> Toggle in Toggle(label.projectedValue, isOn: true).isEnabled(enabled.projectedValue).id("ruler") }
        let trees: [() -> Node] = [
            { Text("Row").contextMenu { toggle() }.node },
            { VStack { Text("Page").toolbar(.top) { toggle() } }.node },
        ]
        for tree in trees {
            enabled.wrappedValue = true
            Renderer.shared.clearInvalidation()
            let renders = Renders()
            let entry = try XCTUnwrap(renders.render(tree()).subtree.first { $0.id == .named("ruler") })
            XCTAssertEqual(entry.properties[isEnabled], .bool(true))
            XCTAssertNil(entry.driven?.attachments[isEnabled], "no state handed on")
            XCTAssertEqual(entry.properties[TextElementContract.text.token], .string("Ruler"), "its words read")

            Renderer.shared.clearInvalidation()
            enabled.wrappedValue = false
            let again = renders.revisit(changed: Renderer.shared.pendingChanges)
            XCTAssertEqual(again.subtree.first { $0.id == .named("ruler") }?.properties[isEnabled], .bool(false))
        }
    }

    /// A toggle of one field of a state - `$view.ruler` - stands in a menu as the field stands, and a choice turns
    /// that field once, through the owner's record.
    func testAToggleOfAStatesFieldTurnsTheFieldInAMenu() throws {
        let view = State(wrappedValue: ViewSettings())
        var writes: [ViewSettings] = []
        view.storage.keep = { writes.append($0) }
        let renders = Renders()
        let tree = {
            Text("Row").contextMenu { Toggle("Ruler", isOn: view.projectedValue.ruler).id("ruler") }.node
        }
        let entry = try XCTUnwrap(renders.render(tree()).subtree.first { $0.id == .named("ruler") })
        XCTAssertEqual(entry.properties[ToggleElementContract.isOn.token], .bool(false))

        XCTAssertTrue(renders.fire(entry.events?[ToggleElementContract.toggled.token] ?? -1, with: [.bool(true)]))
        XCTAssertEqual(view.wrappedValue, ViewSettings(ruler: true, grid: true), "the field turned, the other kept")
        XCTAssertEqual(writes, [ViewSettings(ruler: true, grid: true)], "one write of the owner's record")
    }

    /// A setting with no words stands in no menu and on no bar.
    func testASettingWithNoWordsStandsNowhere() throws {
        for target in [MenuToggleContract.self, ToolbarToggleContract.self] as [any ElementContract.Type] {
            let made = Toggle(true).entry(on: Node(contract: target))
            XCTAssertTrue(made.wordless, target.name)
            XCTAssertTrue(made.refused, target.name)
        }
        XCTAssertEqual(try menu { MenuBuilder.buildExpression(Toggle(true)) }.children.count, 0)
        XCTAssertTrue(bar { ToolbarBuilder.buildExpression(Toggle(true)) }.isEmpty)
    }

    /// Every spelling a menu's or a bar's setting is written with leaves nothing out and nothing refusing.
    func testEverySpellingInUseIsQuiet() {
        let ruler = State(wrappedValue: true)
        let label = State(wrappedValue: "Ruler")
        let spellings = [
            Toggle("Ruler", isOn: true), Toggle("Ruler", isOn: ruler.projectedValue),
            Toggle(label.projectedValue, isOn: ruler.projectedValue),
            Toggle("Ruler", isOn: ruler.projectedValue).onToggled { _ in }.id("ruler"),
            Toggle("Ruler", isOn: true).isEnabled(false).accessibilityIdentifier("ruler"),
            Toggle("Ruler", isOn: true).isEnabled(ruler.projectedValue),
            Toggle(isOn: true) { Label("Ruler", icon: "ruler.png") },
            Toggle(isOn: ruler.projectedValue) { Label("Ruler", icon: "ruler_on.png") }.offIcon("ruler.png"),
        ]
        for target in [MenuToggleContract.self, ToolbarToggleContract.self] as [any ElementContract.Type] {
            for toggle in spellings {
                let made = toggle.entry(on: Node(contract: target))
                XCTAssertEqual(made.leftOut, [], "\(target.name): \(toggle.node)")
                XCTAssertEqual(made.refusing, [], "\(target.name): \(toggle.node)")
            }
        }
    }

    /// A setting of a position that is gone takes no turn from a menu, and nobody hears one.
    func testAMenuSettingCannotTurnAPositionThatIsGone() throws {
        let values = State(wrappedValue: [false])
        let loan = values.projectedValue[0]
        var heard = 0
        let renders = Renders()
        let patch = renders.render(Text("Row").contextMenu {
            Toggle(isOn: loan) { Label("Lock", icon: .lock) }
                .onToggled { _ in heard += 1 }.id("lock")
        }.node)
        let entry = try XCTUnwrap(patch.subtree.first {
            $0.id == .named("lock")
        })
        values.wrappedValue = []
        XCTAssertTrue(renders.fire(entry.events?[.toggled] ?? -1,
                                   with: [.bool(true)]))
        XCTAssertEqual(heard, 0, "the missing setting sent a turn")
    }

    /// A setting written for a menu or a bar itself refuses what a toggle projected there does.
    func testTheHostsOwnSettingConstructorsRefuseTheSameChoices() throws {
        let source = State(wrappedValue: false)
        let readOnly = source.projectedValue.convert { $0 }
        var heard = 0
        let nodes = [
            MenuToggle("Lock", isOn: readOnly)
                .onToggled { _ in heard += 1 }.node,
            ToolbarToggle("Lock", isOn: readOnly)
                .onToggled { _ in heard += 1 }.node,
        ]
        for node in nodes {
            let renders = Renders()
            let patch = renders.render(node)
            XCTAssertTrue(renders.fire(
                try XCTUnwrap(patch.events?[.toggled]), with: [.bool(true)]))
        }
        XCTAssertFalse(source.wrappedValue)
        XCTAssertEqual(heard, 0, "the host's setting announced a refused turn")
    }

    /// A setting turned in a menu on the model shown before the owner took another edits neither.
    func testASettingTurnedBeforeTheReplacementModelIsShownEditsNeither() throws {
        let (first, second) = (Shelf(), Shelf())
        let owner = State(wrappedValue: first)
        var heard = 0
        let renders = Renders()
        let patch = renders.render(Text("Row").contextMenu {
            Toggle("Lock", isOn: owner.projectedValue.locked).onToggled { _ in heard += 1 }.id("lock")
        }.node)
        let event = try XCTUnwrap(patch.subtree.first { $0.id == .named("lock") }?.events?[.toggled])

        Renderer.shared.clearInvalidation()
        owner.wrappedValue = second
        XCTAssertTrue(renders.fire(event, with: [.bool(true)]))
        XCTAssertEqual([first.locked, second.locked], [false, false], "a choice made on the first shelf edited its replacement")
        XCTAssertEqual(heard, 0)

        renders.revisit(changed: Renderer.shared.pendingChanges)
        XCTAssertTrue(renders.fire(event, with: [.bool(true)]))
        XCTAssertEqual([first.locked, second.locked], [false, true])
        XCTAssertEqual(heard, 1)
    }

    /// A model that says nothing of its changes put another shelf in place: the setting turned on the one shown is refused,
    /// and is described again by it, so the next turn is the new shelf's.
    func testARefusedTurnDescribesTheSettingAgain() throws {
        let (first, second) = (Shelf(), Shelf())
        let room = State(wrappedValue: Room(first))
        let renders = Renders()
        let patch = renders.render(Text("Row").contextMenu {
            Toggle("Lock", isOn: room.projectedValue.shelf.locked).id("lock")
        }.node)
        let event = try XCTUnwrap(patch.subtree.first { $0.id == .named("lock") }?.events?[.toggled])

        Renderer.shared.clearInvalidation()
        room.wrappedValue.shelf = second
        XCTAssertTrue(renders.fire(event, with: [.bool(true)]))
        XCTAssertEqual([first.locked, second.locked], [false, false], "a choice made on the first shelf edited its replacement")

        renders.revisit(changed: Renderer.shared.pendingChanges)
        XCTAssertTrue(renders.fire(event, with: [.bool(true)]))
        XCTAssertEqual([first.locked, second.locked], [false, true], "it stayed refused")
    }
}

/// Two settings of a view, held as one state.
private struct ViewSettings: Equatable {
    var ruler = false
    var grid = true
}

/// A model of somebody else's, holding what the user chooses.
@MainActor @Observable
private final class Shelf {
    var locked = false
}

/// A model that says nothing of its changes, holding one that does.
@MainActor
private final class Room {
    var shelf: Shelf

    init(_ shelf: Shelf) { self.shelf = shelf }
}
