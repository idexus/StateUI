// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
import XCTest

/// A part composed of a view of its own, built once and carried while nothing it reads moves, following its toggle.
private struct Dimmed: View {
    let builds: ToggleContentTests.Count

    var body: some View {
        builds.built += 1
        return Text("Sound and badge").controlState(.off, of: Toggle.self) { $0.opacity(0.5) }
    }
}

/// A page whose body states its toggle's value: written again, the toggle is stated anew.
private struct StatedPage: View {
    let on: State<Bool>
    let builds: ToggleContentTests.Count

    var body: some View {
        VStack {
            Toggle("Notifications", isOn: on.wrappedValue) { [builds] face in
                VStack { face.text; Dimmed(builds: builds) }
            }
        }
    }
}

/// A toggle's own content, and a part's look in its toggle's state.
/// Design: docs/design/views/controls.md#a-controls-own-content
@MainActor
final class ToggleContentTests: XCTestCase {
    final class Count { var built = 0 }

    private func said(since count: Int, _ words: String) -> [String] {
        SaidOnce.shared.everySaid.dropFirst(count).filter { $0.contains(words) }
    }

    /// The patches that say anything of a property.
    private func changed(_ patch: HostPatch) -> [HostPatch] {
        patch.subtree.filter { !$0.properties.isEmpty || !$0.clearedProperties.isEmpty }
    }

    override func tearDown() async throws {
        Renderer.shared.clearInvalidation()
    }

    /// A TOGGLE HOLDS CONTENT AS A BUTTON DOES: it says so, its views stand under the slot, deaf to the hand and out of
    /// a reader's way, made on a page alone - a menu and a bar show its words, say `content` is left out and never run
    /// the builder.
    func testAToggleHoldsContentOnAPageAlone() throws {
        let before = SaidOnce.shared.everySaid.count
        let (page, bar, menu) = (Count(), Count(), Count())
        func toggle(_ count: Count) -> Toggle {
            Toggle("Notifications", isOn: true) { face in count.built += 1; return face.text }
        }

        let shown = Renders().settled(VStack { toggle(page) }.node)
        let made = try XCTUnwrap(shown.subtree.first { $0.type == .toggle })
        XCTAssertEqual(made.properties["showsContent"], .bool(true))
        let slot = try XCTUnwrap(shown.subtree.first { $0.type == .controlContent })
        let words = try XCTUnwrap(slot.subtree.first { $0.type == .text })
        XCTAssertEqual(words.properties["ignoresInput"], .bool(true))
        XCTAssertEqual(words.properties["accessibilityPresence"], AccessibilityPresence.hiddenWithContents.memberValue)
        XCTAssertEqual(page.built, 1)

        _ = Renders().render(VStack { Text("Page").toolbar { toggle(bar) } }.node)
        _ = Renders().render(VStack { Text("Page").contextMenu { toggle(menu) } }.node)
        XCTAssertEqual([bar.built, menu.built], [0, 0], "a bar and a menu never make it")
        XCTAssertFalse(said(since: before, "content").isEmpty, "left out by name")
    }

    /// A PART FOLLOWS ITS TOGGLE ON AND OFF as the state bound to it turns, the content not made again.
    func testAPartFollowsItsTogglesValue() throws {
        let on = State(wrappedValue: true)
        let built = Count()
        let renders = Renders()
        let first = renders.settled(VStack {
            Toggle("Notifications", isOn: on.projectedValue) { [built] _ in
                built.built += 1
                return Text("Sound and badge")
                    .controlState(.on, of: Toggle.self) { $0.opacity(1) }
                    .controlState(.off, of: Toggle.self) { $0.opacity(0.5) }
            }
        }.node)
        XCTAssertEqual(first.subtree.first { $0.type == .text }?.properties["opacity"], .number(1))

        Renderer.shared.clearInvalidation()
        on.wrappedValue = false
        let off = changed(renders.revisit(changed: Renderer.shared.pendingChanges))
        XCTAssertEqual(off.first { $0.type == .text }?.properties["opacity"], .number(0.5))
        XCTAssertEqual(built.built, 1, "the content is not made again")
    }

    /// A PART IN A VIEW CARRIED WHOLE FOLLOWS A STATED VALUE: the page states its toggle anew, and the part composed
    /// inside the content - its own view reading nothing that moved - is described again by it.
    func testAPartInACarriedViewFollowsAStatedValue() throws {
        let on = State(wrappedValue: true)
        let built = Count()
        let renders = Renders()
        let first = renders.settled(StatedPage(on: on, builds: built).node)
        XCTAssertNil(first.subtree.first { $0.type == .text && $0.properties["text"] == .string("Sound and badge") }?
            .properties["opacity"])

        Renderer.shared.clearInvalidation()
        on.wrappedValue = false
        let off = renders.revisit(changed: Renderer.shared.pendingChanges)
        XCTAssertEqual(
            off.subtree.first { $0.type == .text && $0.properties["opacity"] != nil }?.properties["opacity"],
            .number(0.5), "the stated value reached the part")
    }

    /// A PART FOLLOWING A TOGGLE'S PRESS IS SAID ONCE: no host reports a toggle's press or the pointer over it.
    func testAPartFollowingATogglesPressIsSaidOnce() {
        let before = SaidOnce.shared.everySaid.count
        _ = Renders().settled(VStack {
            Toggle("Wi-Fi", isOn: true) { face in
                face.text.controlState(.pressed, of: Toggle.self) { $0.opacity(0.5) }
            }
        }.node)
        XCTAssertEqual(said(since: before, "pressed state of the Toggle").count, 1)
    }

    /// A TOGGLE SHOWING CONTENT WITH NO WORDS NEEDS A LABEL: a reader meets the toggle alone, so with empty words and
    /// no `.accessibilityLabel` it is said once; with a label, nothing. Content is written after the toggle's words:
    /// a toggle of no words takes none.
    func testAToggleShowingContentWithNoWordsIsSaidToNeedALabel() {
        let before = SaidOnce.shared.everySaid.count
        _ = Renders().settled(VStack { Toggle("", isOn: true) { _ in Text("Wi-Fi") } }.node)
        XCTAssertEqual(said(since: before, "has no words to name it").count, 1)

        let labeled = SaidOnce.shared.everySaid.count
        _ = Renders().settled(VStack { Toggle("", isOn: true) { _ in Text("Wi-Fi") }.accessibilityLabel("Wi-Fi") }.node)
        _ = Renders().settled(VStack { Toggle("Wi-Fi", isOn: true) { face in face.text } }.node)
        XCTAssertTrue(said(since: labeled, "has no words to name it").isEmpty)
    }
}
