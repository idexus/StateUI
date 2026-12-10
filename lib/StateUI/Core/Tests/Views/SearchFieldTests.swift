// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// A `SearchField` is the platform's search field and a `TextField` a plain one: two controls, each with its own
/// element, its own handle and its own style, sharing what a field of one line holds.
@MainActor
final class SearchFieldTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        _ = drainedActs()
    }

    /// Each control names the element a host makes.
    func testEachControlNamesItsElement() {
        XCTAssertEqual(SearchField("tea").node.type, .searchField)
        XCTAssertEqual(TextField("tea").node.type, .textField)
    }

    /// What is written on a search field reaches the host: its words and their state, its placeholder, the button
    /// that empties it, what it hears, who it is.
    func testWhatIsWrittenOnASearchFieldReachesTheHost() throws {
        let query = State(wrappedValue: "tea")
        let field = SearchField(query.projectedValue).placeholder("Find").showsClearButton(false).onSubmitted {}
            .id("query")
        let patch = Renders().render(stack([field.node], id: "page"))
        let made = try XCTUnwrap(patch.subtree.first { $0.type == .searchField })

        XCTAssertEqual(made.id, .named("query"))
        XCTAssertEqual(made.properties["placeholder"], .string("Find"))
        XCTAssertEqual(made.eventNames, ["submitted"])
        XCTAssertNotNil(made.driven?["text"], "its words are the state's")
        XCTAssertEqual(made.properties["showsClearButton"], .bool(false), "no button")
    }

    /// The button that empties a field follows a state on either control, the field made once.
    func testTheClearButtonFollowsAStateOnEitherControl() throws {
        let shows = State(wrappedValue: true)
        let fields = [SearchField("tea").showsClearButton(shows.projectedValue).node,
                      TextField("tea").showsClearButton(shows.projectedValue).node]
        for field in fields {
            let patch = Renders().render(stack([field], id: "page"))
            let made = try XCTUnwrap(patch.subtree.first { $0.type == field.type })
            XCTAssertNotNil(made.driven?["showsClearButton"], "\(field.type)")
        }
    }

    /// A search field written under the id a plain field stood under is another element: the host is handed a field
    /// made anew, the plain one gone with what it heard.
    func testASearchFieldInAPlainFieldsPlaceIsAnotherElement() throws {
        let renders = Renders()
        var submitted = 0
        func tree(_ searching: Bool) -> Node {
            let field: Node = searching
                ? SearchField("tea").id("query").node
                : TextField("tea").onSubmitted { submitted += 1 }.id("query").node
            return stack([field], id: "fields")
        }

        let first = renders.render(tree(false))
        XCTAssertEqual(first.subtree.map(\.type), ["Stack", .textField])
        let plain = try XCTUnwrap(first.subtree.first { $0.type == .textField })
        let submit = try XCTUnwrap(plain.events?[SubmitElementContract.submitted.token])
        XCTAssertFalse(renders.render(tree(false)).subtree.contains { $0.fresh }, "the same control again makes nothing")

        let flipped = renders.render(tree(true))
        let search = try XCTUnwrap(flipped.subtree.first { $0.type == .searchField })
        XCTAssertTrue(search.fresh, "made anew")
        XCTAssertEqual(search.id, .named("query"), "under the same id")
        XCTAssertEqual(search.eventNames, [], "hearing nothing the plain field heard")
        XCTAssertFalse(flipped.subtree.contains { $0.type == .textField }, "the plain field is gone")
        XCTAssertFalse(renders.fire(submit), "its handler revoked")
        XCTAssertEqual(submitted, 0, "and heard by nobody")

        let back = renders.render(tree(false))
        XCTAssertTrue(try XCTUnwrap(back.subtree.first { $0.type == .textField }).fresh, "and back, anew again")
    }

    /// A search field's handle performs through it: the act is queued with where the field stands.
    func testAHandleActsThroughASearchField() async throws {
        let renders = Renders()
        let handle = Control<SearchField>()
        renders.render(stack([SearchField("tea").id("query").control(handle).node], id: "acts"))
        _ = drainedActs()

        let focusing = Task.immediate { @MainActor in try await handle.focus() }
        let queued = drainedActs()
        XCTAssertEqual(queued.map(\.name), ["FocusElement.focus"])
        XCTAssertEqual(queued.first?.arguments, [.values([.string("acts"), .string("query")])])
        for id in queued.compactMap(\.completion) {
            ReplyBuffer.current = .finished([.bool(true)])
            _ = Renderer.shared.dispatch(id)
        }
        stateUIRunJobs()
        let took = try await focusing.value
        XCTAssertTrue(took)
    }

    // MARK: - Styles

    /// Each control wears its own style and not the other's.
    func testEachControlWearsItsOwnStyle() {
        let sheet = StyleSheet {
            Style<SearchField>().textColor(.red)
            Style<TextField>().font(.size(14)).textColor(.black)
        }

        let search = Renders().render(SearchField("tea").node, styles: sheet)
        let plain = Renders().render(TextField("tea").node, styles: sheet)
        XCTAssertEqual(search.properties["textColor"], Color.red.memberValue, "a search field's own")
        XCTAssertNil(search.properties["fontSize"], "and none of a text field's")
        XCTAssertEqual(plain.properties["textColor"], Color.black.memberValue, "a text field's own")
    }

    /// A style asked for by its key is worn in place of the control's, and the platform's look wears none.
    func testAKeyedStyleIsWornAndThePlatformsLookWearsNone() {
        let sheet = StyleSheet {
            Style<SearchField>().textColor(.red)
            Style<SearchField>(.quiet).font(.size(20))
        }

        let keyed = Renders().render(SearchField("tea").style(.quiet).node, styles: sheet)
        let native = Renders().render(SearchField("tea").style(.platform).node, styles: sheet)
        XCTAssertEqual(keyed.properties["fontSize"], .number(20), "the keyed one")
        XCTAssertNil(keyed.properties["textColor"], "which the control's does not stand under")
        XCTAssertNil(native.properties["fontSize"], "the platform's look")
        XCTAssertNil(native.properties["textColor"])
    }
}

extension StyleKey where Target == SearchField {
    /// A key of this file's own.
    fileprivate static let quiet = StyleKey("searchField.quiet")
}
