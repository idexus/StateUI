// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// A `TextField` says its kind, and the kind names the element a host makes: a plain field, or the platform's
/// search field. Both are one control to its author - what is written on it, a style of it, a handle on it.
@MainActor
final class TextFieldKindTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        _ = drainedActs()
    }

    /// A field saying no kind is a plain one, a search field is the search field's element, and the kind said last
    /// stands.
    func testAKindNamesTheElementAHostMakes() {
        XCTAssertEqual(TextField("tea").node.type, .textField)
        XCTAssertEqual(TextField("tea").kind(.plain).node.type, .textField)
        XCTAssertEqual(TextField("tea").kind(.search).node.type, .searchField)
        XCTAssertEqual(TextField("tea").kind(.search).kind(.plain).node.type, .textField)
        XCTAssertEqual(TextField("tea").kind(.plain).kind(.search).node.type, .searchField)
    }

    /// What is written on a field reaches the host whichever side of its kind it stands on: its words and their
    /// state, its placeholder, whether it hides them and shows the button that empties it, what it hears, who it is.
    func testWhatIsWrittenStandsOnEitherSideOfTheKind() throws {
        for kind in TextFieldKind.allCases {
            let query = State(wrappedValue: "tea")
            let fields: [TextField] = [
                TextField(query.projectedValue).placeholder("Find").isPassword(true).showsClearButton(false)
                    .onSubmitted {}.id("query").kind(kind),
                TextField(query.projectedValue).kind(kind).placeholder("Find").isPassword(true).showsClearButton(false)
                    .onSubmitted {}.id("query"),
            ]
            let type: NodeType = kind == .search ? .searchField : .textField
            for field in fields {
                let patch = Renders().render(stack([field.node], id: "page"))
                let made = try XCTUnwrap(patch.subtree.first { $0.type == type }, "\(kind)")

                XCTAssertEqual(made.id, .named("query"))
                XCTAssertEqual(made.properties["placeholder"], .string("Find"))
                XCTAssertEqual(made.eventNames, ["submitted"])
                XCTAssertNotNil(made.driven?["text"], "\(kind): its words are the state's")
                XCTAssertEqual(made.properties["isPassword"], .bool(true), "\(kind): hidden")
                XCTAssertEqual(made.properties["showsClearButton"], .bool(false), "\(kind): no button")
            }
        }
    }

    /// Whether a field hides its words is a state's on either kind, on either side of the kind: the host sets it as
    /// it stands, the field made once.
    func testWhetherItHidesItsWordsFollowsAStateOnEitherKind() throws {
        for kind in TextFieldKind.allCases {
            let hidden = State(wrappedValue: true)
            let fields: [TextField] = [
                TextField("tea").kind(kind).isPassword(hidden.projectedValue).showsClearButton(hidden.projectedValue),
                TextField("tea").isPassword(hidden.projectedValue).showsClearButton(hidden.projectedValue).kind(kind),
            ]
            for field in fields {
                let patch = Renders().render(stack([field.node], id: "page"))
                let made = try XCTUnwrap(patch.subtree.first { $0.type == (kind == .search ? .searchField : .textField) })

                XCTAssertNotNil(made.driven?["isPassword"], "\(kind)")
                XCTAssertNotNil(made.driven?["showsClearButton"], "\(kind)")
            }
        }
    }

    /// Every kind's element wears the same members, so nothing written on a field is lost to the kind it says.
    func testEveryKindsElementWearsTheSameMembers() {
        func names(_ element: any ElementContract.Type) -> [String] {
            element.worn.flatMap { $0.members.map(\.name) }.sorted()
        }
        let plain = names(TextFieldKind.plain.contract)

        for kind in TextFieldKind.allCases {
            XCTAssertEqual(names(kind.contract), plain, "\(kind)")
        }
        XCTAssertTrue(plain.contains("isPassword"), "the members are read")
    }

    /// Another kind under one id is another element: the host is handed a field made anew, the one before it gone,
    /// and the handle stands on the new one where the old one stood.
    func testAnotherKindUnderOneIdIsAnotherElement() throws {
        let renders = Renders()
        let handle = Control<TextField>()
        func tree(_ kind: TextFieldKind) -> Node {
            stack([TextField("tea").kind(kind).id("query").control(handle).node], id: "kinds")
        }

        let first = renders.render(tree(.plain))
        XCTAssertEqual(first.subtree.map(\.type), ["Stack", .textField])
        let place = try handle.address.target

        let same = renders.render(tree(.plain))
        XCTAssertFalse(same.subtree.contains { $0.fresh }, "the same kind said again makes nothing")

        let flipped = renders.render(tree(.search))
        let search = try XCTUnwrap(flipped.subtree.first { $0.type == .searchField })
        XCTAssertTrue(search.fresh, "made anew")
        XCTAssertEqual(search.id, .named("query"), "under the same id")
        XCTAssertFalse(flipped.subtree.contains { $0.type == .textField }, "the plain field is gone")
        XCTAssertEqual(try handle.address.target, place, "the handle stands where it stood")
        XCTAssertEqual(renders.wearing()[ObjectIdentifier(handle.address)]?.count, 1, "on one view")

        let back = renders.render(tree(.plain))
        XCTAssertTrue(try XCTUnwrap(back.subtree.first { $0.type == .textField }).fresh, "and back, anew again")
    }

    /// A handle of a `TextField` performs through a search field as through a plain one: the act is queued with
    /// where the field stands.
    func testAHandleActsThroughASearchField() async throws {
        let renders = Renders()
        let handle = Control<TextField>()
        renders.render(stack([TextField("tea").kind(.search).id("query").control(handle).node], id: "acts"))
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

    /// The style every text field wears reaches both kinds.
    func testAStyleOfATextFieldReachesBothKinds() {
        let sheet = StyleSheet { Style<TextField>().fontSize(14) }

        for kind in TextFieldKind.allCases {
            let field = Renders().render(TextField("tea").kind(kind).node, styles: sheet)
            XCTAssertEqual(field.properties["fontSize"], .number(14), "\(kind)")
        }
    }

    /// A style for a kind stands over the one every field wears, worn by fields of that kind and by no other; a field
    /// saying no kind is a plain one.
    func testAStyleForAKindStandsOverTheOneEveryFieldWears() {
        let sheet = StyleSheet {
            Style<TextField>(kind: .search).textColor(.red)
            Style<TextField>().fontSize(14).textColor(.black)
        }
        let plains = StyleSheet {
            Style<TextField>(kind: .plain).textColor(.blue)
            Style<TextField>().fontSize(14).textColor(.black)
        }

        let search = Renders().render(TextField("tea").kind(.search).node, styles: sheet)
        let plain = Renders().render(TextField("tea").kind(.plain).node, styles: sheet)
        XCTAssertEqual(search.properties["textColor"], Color.red.memberValue, "the kind's own")
        XCTAssertEqual(search.properties["fontSize"], .number(14), "and the rest of the one every field wears")
        XCTAssertEqual(plain.properties["textColor"], Color.black.memberValue, "the other kind wears none of it")

        let unsaid = Renders().render(TextField("tea").node, styles: plains)
        let searching = Renders().render(TextField("tea").kind(.search).node, styles: plains)
        XCTAssertEqual(unsaid.properties["textColor"], Color.blue.memberValue, "a field saying no kind is plain")
        XCTAssertEqual(searching.properties["textColor"], Color.black.memberValue, "a plain field's reaches no search")
    }

    /// A style asked for by its key is worn by either kind in place of the kind's, and the platform's look wears none.
    func testAKeyedStyleIsWornByEitherKindAndThePlatformsLookWearsNone() {
        let sheet = StyleSheet {
            Style<TextField>().fontSize(14)
            Style<TextField>(kind: .search).textColor(.red)
            Style<TextField>(.quiet).fontSize(20)
        }

        for kind in TextFieldKind.allCases {
            let keyed = Renders().render(TextField("tea").kind(kind).style(.quiet).node, styles: sheet)
            let native = Renders().render(TextField("tea").kind(kind).style(.platform).node, styles: sheet)

            XCTAssertEqual(keyed.properties["fontSize"], .number(20), "\(kind): the keyed one")
            XCTAssertNil(keyed.properties["textColor"], "\(kind): which the kind's does not stand under")
            XCTAssertNil(native.properties["fontSize"], "\(kind): the platform's look")
            XCTAssertNil(native.properties["textColor"], "\(kind)")
        }
    }

    /// Two sheets differing in the kind a style is for are two sheets.
    func testSheetsOfStylesForDifferentKindsDiffer() {
        let one = StyleSheet { Style<TextField>(kind: .search).textColor(.red) }
        let other = StyleSheet { Style<TextField>(kind: .plain).textColor(.red) }

        XCTAssertFalse(StyleSheet.same(one, other))
        XCTAssertTrue(StyleSheet.same(one, StyleSheet { Style<TextField>(kind: .search).textColor(.red) }))
    }
}

extension StyleKey where Target == TextField {
    /// A key of this file's own.
    fileprivate static let quiet = StyleKey("textFieldKind.quiet")
}
