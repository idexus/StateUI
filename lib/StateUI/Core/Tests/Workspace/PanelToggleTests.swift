// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
import XCTest

/// A toggle among a panel's tools, and the setting standing for it in its group's `…` - in the menu beside the
/// tabs and in its twin listing them.
@MainActor
final class PanelToggleTests: XCTestCase {
    private typealias F = SplitLayoutFixture
    private let isOn = ToggleElementContract.isOn.token
    private let toggled = ToggleElementContract.toggled.token

    /// A workspace of one group holding one tab, its panel's tools `tools`.
    private func page(@ToolbarBuilder _ tools: @escaping @MainActor () -> ToolbarContent) -> Node {
        let layout = State(F.documents(.group([.document(1)])))
        let content: @MainActor (SplitGroupContext<F.Item>) -> ToolbarContent = { _ in tools() }
        return ZStack {
            SplitWorkspace(layout.projectedValue) { tab in SplitTab("\(tab.item)") { Text("\(tab.item)") } }
                .panelToolbar(content)
        }.node
    }

    /// The settings saying `words` in the group's two menus.
    private func settings(_ words: String, in patch: HostPatch) throws -> [HostPatch] {
        let holder = try XCTUnwrap(patch.children.first { $0.type == SplitWorkspaceContract.nodeType })
        let value = try XCTUnwrap(holder.properties[.arrangement])
        guard case .group(let group)? = SplitWorkspaceArrangement(memberValue: value)?.root else {
            XCTFail("the workspace stands as one group")
            return []
        }
        return [group.menu, group.menuWithTabs].compactMap { id in holder.subtree.first { $0.id == id } }.flatMap { menu in
            menu.subtree.filter { $0.type == MenuToggleContract.nodeType && $0.properties[.text] == .string(words) }
        }
    }

    /// The setting stands checked as the state stands as the menu is described, no state handed on - a menu is
    /// walked from the tree - and a write describes the two entries again, nothing else.
    func testASettingStandsAsItsStateWithNoStateHandedOn() throws {
        let ruler = State(wrappedValue: true)
        let renders = Renders()
        let entries = try settings("Ruler", in: renders.render(page { Toggle("Ruler", isOn: ruler.projectedValue) }))
        XCTAssertEqual(entries.count, 2, "in the … and in its twin listing the tabs")
        for entry in entries {
            XCTAssertEqual(entry.properties[isOn], .bool(true), "checked as the state stands")
            XCTAssertNil(entry.driven?.attachments[isOn], "no state handed on")
        }

        Renderer.shared.clearInvalidation()
        ruler.wrappedValue = false
        let again = renders.revisit(changed: Renderer.shared.pendingChanges)
        let described = again.subtree.filter { !$0.properties.isEmpty }
        XCTAssertEqual(described.map(\.type), [MenuToggleContract.nodeType, MenuToggleContract.nodeType],
                       "the two entries described again, nothing else")
        XCTAssertEqual(described.map { $0.properties[isOn] }, [.bool(false), .bool(false)])
    }

    /// Choosing the setting writes the state once, before the toggle's own handler hears it.
    func testChoosingTheSettingWritesTheStateOnceBeforeTheToggleHearsIt() throws {
        let ruler = State(wrappedValue: false)
        var writes: [Bool] = []
        ruler.storage.keep = { writes.append($0) }
        var heard: [Bool] = []
        let renders = Renders()
        let entry = try XCTUnwrap(settings("Ruler", in: renders.render(page {
            Toggle("Ruler", isOn: ruler.projectedValue).onToggled { _ in heard.append(ruler.wrappedValue) }
        })).first)

        XCTAssertTrue(renders.fire(entry.events?[toggled] ?? -1, with: [.bool(true)]))
        XCTAssertEqual(writes, [true], "the state written once")
        XCTAssertEqual(heard, [true], "and the toggle heard it after, once")
    }

    /// A toggle given a value, not a state, stands in the menu as written, and its handler hears the choice.
    func testAOneWayToggleStandsAsWrittenAndItsHandlerHearsTheChoice() throws {
        var heard: [Bool] = []
        let renders = Renders()
        let entry = try XCTUnwrap(settings("Grid", in: renders.render(page {
            Toggle("Grid", isOn: true).onToggled { heard.append($0) }
        })).first)

        XCTAssertEqual(entry.properties[isOn], .bool(true))
        XCTAssertTrue(renders.fire(entry.events?[toggled] ?? -1, with: [.bool(false)]))
        XCTAssertEqual(heard, [false])
    }

    /// A toggle disabled by a state is disabled in the menu, read as it is described; one not shown, or with no
    /// words, stands in no menu.
    func testAToggleFaresInTheMenuAsAButtonDoes() throws {
        let enabled = State(wrappedValue: false)
        let renders = Renders()
        let patch = renders.render(page {
            Toggle("Ruler", isOn: true).isEnabled(enabled.projectedValue)
            Toggle("Grid", isOn: true).isVisible(false)
            Toggle(true)
        })
        let ruler = try settings("Ruler", in: patch)
        XCTAssertEqual(ruler.map { $0.properties[.isEnabled] }, [.bool(false), .bool(false)])
        XCTAssertNil(ruler.first?.driven?.attachments[.isEnabled], "no state handed on")
        XCTAssertEqual(try settings("Grid", in: patch).count, 0, "a toggle not shown stands in no menu")
        XCTAssertEqual(patch.subtree.filter { $0.type == MenuToggleContract.nodeType }.count, 2, "nor one with no words")
    }

    /// A toggle tied to a state the entry could not write stands in no menu: a mark that cannot turn is no setting.
    func testAStateTheEntryCannotWriteKeepsItOut() {
        let ruler = State(wrappedValue: true)
        var toggle = Toggle("Ruler", isOn: ruler.projectedValue).node
        XCTAssertNotNil(MenuToggle(mirroring: toggle), "a state carried both ways stands")
        toggle.driven[isOn]?.write = nil
        XCTAssertNil(MenuToggle(mirroring: toggle))
    }

    /// What names the tool - its id, its shortcut, its name for automation - stays the tool's, where it stands.
    func testWhatNamesTheToolStaysTheTools() throws {
        let renders = Renders()
        let entries = try settings("Ruler", in: renders.render(page {
            Toggle("Ruler", isOn: true).id("ruler").keyboardShortcut("r").accessibilityIdentifier("ruler")
        }))
        XCTAssertEqual(entries.count, 2)
        for entry in entries {
            XCTAssertNotEqual(entry.id, .named("ruler"))
            XCTAssertNil(entry.properties[ShortcutElementContract.keyboardShortcut.token])
            XCTAssertNil(entry.properties[AutomationElementContract.accessibilityIdentifier.token])
        }
    }
}
