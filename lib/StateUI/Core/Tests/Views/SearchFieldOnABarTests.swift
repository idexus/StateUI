// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
import XCTest

/// What a search narrows: the words searched for, and where.
private struct Filter: Equatable, Sendable {
    var query = ""
    var scope = 0
}

/// A page whose body reads what is searched for, its bar searching it.
private struct SearchPage: View {
    @State var query = ""

    var body: some View {
        Text("Results: \(query)")
            .toolbar { SearchField($query).placeholder("Search").id("search") }
    }
}

/// A `SearchField` written on a bar is the bar's search: its text crosses as it does in content - the state's own
/// attachment, both ways - so typing writes the state once, a program's write reaches the field, and neither
/// describes the page again; what the bar's search does not show is left out by name, and what it cannot honor keeps
/// it off.
@MainActor
final class SearchFieldOnABarTests: XCTestCase {
    private let text = TextElementContract.text.token

    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    /// A page whose top bar holds `items`.
    private func page(@ToolbarBuilder _ items: @escaping () -> ToolbarContent) -> Node {
        VStack { Text("Page").toolbar(.top, items) }.node
    }

    /// The bar's search in `patch`.
    private func search(in patch: HostPatch) throws -> HostPatch {
        try XCTUnwrap(patch.subtree.first { $0.id == .named("search") })
    }

    /// The state attachment its text crosses by.
    private func attachment(in patch: HostPatch) throws -> HostStateAttachment {
        try XCTUnwrap(try search(in: patch).driven?[.text], "the bar's search is handed the state, not its value")
    }

    func testASearchFieldOnABarIsTheBarsSearchHandedItsState() throws {
        let query = State(wrappedValue: "rain")
        let patch = Renders().render(page { SearchField(query.projectedValue).placeholder("Search").id("search") })
        let item = try search(in: patch)
        XCTAssertEqual(item.type, ToolbarSearchFieldContract.nodeType)
        XCTAssertEqual(item.properties[PlaceholderElementContract.placeholder.token], .string("Search"))
        XCTAssertNil(item.properties[text], "its text is the state's, never a value read as the bar is described")

        let tie = try attachment(in: patch)
        let inContent = try XCTUnwrap(Renders().render(SearchField(query.projectedValue).node).driven?[.text])
        XCTAssertEqual(tie, inContent, "the attachment a field in content is handed")
        XCTAssertEqual(tie.direction, .inOut)
        XCTAssertEqual(HostBoundary.value(for: tie), .string("rain"))
    }

    func testTypingWritesTheStateOnceAndDescribesNothing() throws {
        let query = State(wrappedValue: "")
        var writes: [String] = []
        query.storage.keep = { writes.append($0) }
        let tie = try attachment(in: Renders().render(page { SearchField(query.projectedValue).id("search") }))

        Renderer.shared.clearInvalidation()
        XCTAssertTrue(HostBoundary.report(.string("rain"), through: tie))
        XCTAssertEqual(query.wrappedValue, "rain")
        XCTAssertEqual(writes, ["rain"], "one write")
        XCTAssertFalse(Renderer.shared.needsRender, "the bar read no query as it was described")
    }

    func testAProgramsWriteReachesTheFieldAndDescribesNothing() throws {
        let query = State(wrappedValue: "")
        var submitted = 0
        let tie = try attachment(in: Renders().render(page {
            SearchField(query.projectedValue).onSubmitted { submitted += 1 }.id("search")
        }))

        _ = Renderer.shared.hostCycle(now: 0, reducesMotion: false)
        Renderer.shared.clearInvalidation()
        query.wrappedValue = "snow"
        let cycle = Renderer.shared.hostCycle(now: 0, reducesMotion: false)
        XCTAssertEqual(cycle.changes.first { $0.state == tie.state }?.value, .string("snow"),
                       "the host's next cycle hands the bar's field the write")
        XCTAssertFalse(Renderer.shared.needsRender, "nothing is described again")
        XCTAssertEqual(submitted, 0, "and nothing heard")
    }

    func testTypingIntoAFieldOfAStateWritesTheOwnersRecordOnce() throws {
        let filter = State(wrappedValue: Filter(scope: 2))
        var writes: [Filter] = []
        filter.storage.keep = { writes.append($0) }
        let tie = try attachment(in: Renders().render(page { SearchField(filter.projectedValue.query).id("search") }))

        XCTAssertTrue(HostBoundary.report(.string("rain"), through: tie))
        XCTAssertEqual(filter.wrappedValue, Filter(query: "rain", scope: 2), "the field written, the other kept")
        XCTAssertEqual(writes, [Filter(query: "rain", scope: 2)], "one write of the owner's record")
    }

    /// A page reading what is searched for is described again as the user types; its bar's search is handed neither
    /// the text it already shows nor its attachment again.
    func testTypingIntoAPageReadingTheQueryLeavesItsFieldAlone() throws {
        let renders = Renders()
        let tie = try attachment(in: renders.settled(Node.page(SearchPage())))

        XCTAssertTrue(HostBoundary.report(.string("alpha"), through: tie))
        let again = renders.settled(Node.page(SearchPage()), changed: Renderer.shared.pendingChanges)
        XCTAssertEqual(again.subtree.first { $0.type == .text }?.properties[text], .string("Results: alpha"),
                       "the page read it")
        let field = again.subtree.first { $0.id == .named("search") }
        XCTAssertNil(field?.properties[text], "the field is not handed what it shows")
        XCTAssertNil(field?.driven, "nor its attachment again")
    }

    /// The bar's search stands where it stood as an item before it comes and goes: matched by its id, it is the
    /// same element - a search the user opened stays open.
    func testTheBarsSearchStaysItselfAsAnItemBeforeItComes() throws {
        let sharing = State(wrappedValue: false)
        let query = State(wrappedValue: "")
        let renders = Renders()
        let tree = {
            self.page {
                Button("Add") {}
                if sharing.wrappedValue { Button("Share") {} }
                SearchField(query.projectedValue).id("search")
            }
        }
        XCTAssertNotNil(renders.render(tree()).subtree.first { $0.id == .named("search") })

        sharing.wrappedValue = true
        let again = renders.settled(tree(), changed: Renderer.shared.pendingChanges)
        XCTAssertNotEqual(again.subtree.first { $0.id == .named("search") }?.fresh, true, "the same element, untouched")
        XCTAssertTrue(again.subtree.filter { $0.type == ToolbarSearchFieldContract.nodeType }.allSatisfy { !$0.fresh })
    }

    /// One id written on an item of a view's top bar and on one of its foot: each bar's item stays itself, the two
    /// groups told apart by their bar, nothing said of a shared identity.
    func testOneIdOnATopAndAFootItemOfOneViewStandsTwice() throws {
        let node = Text("Page")
            .toolbar { Button("Top") {}.id("act") }
            .toolbar(.bottom) { Button("Foot") {}.id("act") }.node
        let groups = node.children.filter { $0.type == ToolbarGroupContract.nodeType }
        XCTAssertEqual(groups.count, 2, "both stand")
        XCTAssertNotNil(groups.first?.identity, "each its item's")
        XCTAssertNotEqual(groups.first?.identity, groups.last?.identity, "told apart by their bar")
    }

    func testAWrittenTextAndASubmitAreTheBarsSearchs() throws {
        var submitted = 0
        let renders = Renders()
        let item = try search(in: renders.render(page {
            SearchField("rain").onSubmitted { submitted += 1 }.isEnabled(false).accessibilityIdentifier("find").id("search")
        }))
        XCTAssertEqual(item.properties[text], .string("rain"))
        XCTAssertEqual(item.properties[EnabledElementContract.isEnabled.token], .bool(false))
        XCTAssertEqual(item.properties[AutomationElementContract.accessibilityIdentifier.token], .string("find"))
        XCTAssertTrue(renders.fire(item.events?[SubmitElementContract.submitted.token] ?? -1))
        XCTAssertEqual(submitted, 1)
    }

    /// Being enabled and the placeholder from a state are read as the bar is described, as a bar's item's are.
    func testAPlaceholderFromAStateIsReadAsTheBarIsDescribed() throws {
        let hint = State(wrappedValue: "Search mail")
        let query = State(wrappedValue: "")
        let renders = Renders()
        let tree = { self.page { SearchField(query.projectedValue).placeholder(hint.projectedValue).id("search") } }
        let item = try search(in: renders.render(tree()))
        XCTAssertEqual(item.properties[PlaceholderElementContract.placeholder.token], .string("Search mail"))

        Renderer.shared.clearInvalidation()
        hint.wrappedValue = "Search notes"
        let again = renders.revisit(changed: Renderer.shared.pendingChanges)
        XCTAssertEqual(again.subtree.first { $0.id == .named("search") }?.properties[
            PlaceholderElementContract.placeholder.token], .string("Search notes"))
    }

    /// A look the bar's search does not wear is left out by name and the field stands; typing heard by an event, or a
    /// handle, keeps it off the bar - each said.
    func testWhatTheBarsSearchCannotShowIsLeftOutByName() throws {
        let query = State(wrappedValue: "")
        let looked = Renders().render(page {
            SearchField(query.projectedValue).font(.size(20)).showsClearButton(false).id("search")
        })
        XCTAssertEqual(try search(in: looked).type, ToolbarSearchFieldContract.nodeType, "it stands")
        XCTAssertTrue(hasComplained(SearchField.leftOutOfABar(["fontSize", "showsClearButton"])))

        let heard = Renders().render(page { SearchField("").onTextChanged { _ in }.id("search") })
        XCTAssertNil(heard.subtree.first { $0.id == .named("search") }, "typing heard by an event keeps it off")
        XCTAssertTrue(hasComplained(SearchField.refusedOnABar(["textChanged"])))

        let handled = Renders().render(page { SearchField(query.projectedValue).control(Control<SearchField>()).id("search") })
        XCTAssertNil(handled.subtree.first { $0.id == .named("search") }, "a handle keeps it off")
    }

    /// Every member a `SearchField` can write is the bar's search's, left out or keeping it off - one of the three;
    /// its text is its own, and being shown as a value is honored.
    func testEveryMemberASearchFieldWritesHasOneFate() {
        for contract in SearchFieldContract.worn {
            for case let member as any PropertyMember in contract.members {
                let key = PropertyKey("\(contract.name).\(member.name)")
                var field = SearchField("rain")
                field.node.properties[key] = .bool(true)
                let made = field.barItem()
                let fates = [
                    made.made.properties[key] != nil && key != text, made.leftOut.contains(member.name),
                    made.refusing.contains(member.name),
                ].filter { $0 }.count
                let honored = key == VisualElementContract.isVisible.token || key == text
                XCTAssertEqual(fates, honored ? 0 : 1, key.name)
            }
        }
    }

    /// A page's search stands on its top bar: written on its foot it is left out, which is said.
    func testOnAPagesFootItIsLeftOut() throws {
        let query = State(wrappedValue: "")
        let patch = Renders().render(VStack {
            Text("Page").toolbar(.bottom) {
                SearchField(query.projectedValue).id("search")
                Button("Add") {}.id("add")
            }
        }.node)
        XCTAssertNil(patch.subtree.first { $0.id == .named("search") })
        XCTAssertNotNil(patch.subtree.first { $0.id == .named("add") }, "the rest stands")
        XCTAssertTrue(hasComplained(SearchField.offTheFoot))
    }

    /// Among a panel's tools a search field stands in the header as written.
    func testInAPanelsHeaderItStandsAsWritten() throws {
        let layout = State(SplitLayoutFixture.documents(.group([.document(1)])))
        let query = State(wrappedValue: "")
        let patch = Renders().render(ZStack {
            SplitWorkspace(layout.projectedValue) { tab in SplitTab("\(tab.item)") { Text("\(tab.item)") } }
                .panelToolbar { _ in SearchField(query.projectedValue).id("search") }
        }.node)
        let holder = try XCTUnwrap(patch.children.first { $0.type == SplitWorkspaceContract.nodeType })
        let value = try XCTUnwrap(holder.properties[.arrangement])
        guard case .group(let group)? = SplitWorkspaceArrangement(memberValue: value)?.root else {
            return XCTFail("the workspace stands as one group")
        }
        let tools = try XCTUnwrap(holder.subtree.first { $0.id == group.tools })
        XCTAssertEqual(tools.children.map(\.type), [SearchFieldContract.nodeType])
        XCTAssertNotNil(tools.children.first?.driven?[.text], "its text the state's, as in content")
        XCTAssertTrue(hasComplained(SplitGroupMenu.searchOutOfTheMenu),
                      "a header giving its tools up to its … leaves the field out, which is said")
    }
}
