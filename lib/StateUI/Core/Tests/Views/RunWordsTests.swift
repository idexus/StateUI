// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// A text whose second run's words change as the tree says.
private struct Rebuilt: View {
    let second: State<String>

    var body: some View {
        Text {
            TextSpan("📌")
            TextSpan(second.wrappedValue)
        }
    }
}

/// The same text, its second run's words read from a state, shown while `shows` says.
private struct Bound: View {
    let second: State<String>
    var shows = State(wrappedValue: true)

    var body: some View {
        Text {
            TextSpan("📌")
            if shows.wrappedValue {
                TextSpan(second.projectedValue)
            }
        }
    }
}

/// The patch as a host meets it: each element's type, what it says and how its children change, all the way down.
private func shape(_ patch: HostPatch) -> String {
    let said = patch.properties.map { "\($0.key.name)=\($0.value)" }.sorted().joined(separator: ",")
    let children: String = switch patch.children {
    case .unchanged: ""
    case .changed(let changed): " changed{" + changed.map(shape).joined(separator: "; ") + "}"
    case .arranged(let arranged): " arranged{" + arranged.map(shape).joined(separator: "; ") + "}"
    }
    return "\(patch.type)\(patch.replace ? "!" : "")[\(said)]\(patch.driven == nil ? "" : " carried")\(children)"
}

/// A run's words from a state are read as the run is described - the run their reader - and what reaches the host is
/// what a rebuild changing the run's words sends, with no state of its own carried there.
@MainActor
final class RunWordsTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    /// A write to the run's state sends the host the patch a rebuild changing the run's words sends.
    func testAWriteSendsWhatARebuildSends() {
        let rebuilt = State(wrappedValue: "📌")
        let renders = Renders()
        renders.render(Node.page(Rebuilt(second: rebuilt)))
        rebuilt.wrappedValue = "e\u{301}📌"
        let byRebuild = shape(renders.revisit(changed: Renderer.shared.pendingChanges))

        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        let bound = State(wrappedValue: "📌")
        let boundRenders = Renders()
        boundRenders.render(Node.page(Bound(second: bound)))
        bound.wrappedValue = "e\u{301}📌"
        let byWrite = shape(boundRenders.revisit(changed: Renderer.shared.pendingChanges))

        XCTAssertEqual(byWrite, byRebuild)
        XCTAssertTrue(byWrite.contains("TextSpan[TextElement.text=string(\"e\u{301}📌\")]"), byWrite)
    }

    /// The run's words reach the host as words, never as a state the host carries.
    func testItsWordsAreNoStateTheHostCarries() throws {
        let patch = Renders().render(Node.page(Bound(second: State(wrappedValue: "📌"))))
        let runs = patch.subtree.filter { $0.type == TextSpanContract.nodeType }
        XCTAssertEqual(runs.map { $0.properties[TextElementContract.text.token] }, [.string("📌"), .string("📌")])
        XCTAssertTrue(runs.allSatisfy { $0.driven == nil }, "no state carried to the host")
    }

    /// A text turning from its words to runs under one id leaves its words behind: the host is told to clear them
    /// as the runs come, and turning back takes the runs away as the words come.
    func testATextTurningFromWordsToRunsClearsItsWords() throws {
        let renders = Renders()
        renders.render(stack([Text("own").id("words").node], id: "root"))
        let runs = try XCTUnwrap(renders.render(stack([Text { TextSpan("runs") }.id("words").node], id: "root"))
            .child("words"))
        XCTAssertEqual(runs.clearedProperties, [TextElementContract.text.token], "its words cleared")
        XCTAssertNil(runs.properties[TextElementContract.text.token])
        guard case .arranged(let spans)? = Optional(runs.children) else { return XCTFail("its runs arranged") }
        XCTAssertEqual(spans.map(\.type), [TextSpansContract.nodeType])

        let words = try XCTUnwrap(renders.render(stack([Text("own").id("words").node], id: "root")).child("words"))
        XCTAssertEqual(words.properties[TextElementContract.text.token], .string("own"))
        guard case .arranged(let none)? = Optional(words.children) else { return XCTFail("its runs taken away") }
        XCTAssertEqual(none.count, 0)
    }

    /// A run taken away reads its state no more: a write to it changes nothing.
    func testARunTakenAwayReadsNothing() {
        let second = State(wrappedValue: "📌")
        let shows = State(wrappedValue: true)
        let renders = Renders()
        renders.render(Node.page(Bound(second: second, shows: shows)))
        shows.wrappedValue = false
        _ = renders.revisit(changed: Renderer.shared.pendingChanges)

        second.wrappedValue = "e\u{301}📌"
        let after = renders.revisit(changed: Renderer.shared.pendingChanges)
        XCTAssertFalse(shape(after).contains("TextSpan"), shape(after))
        XCTAssertFalse(shape(after).contains("e\u{301}"), "the words reach no host")
    }
}
