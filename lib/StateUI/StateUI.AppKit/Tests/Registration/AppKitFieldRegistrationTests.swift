// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
import XCTest

/// The fields, realized through the registry, and the silence they keep: a text
/// the host CARRIES IN is the host's to write, so the tree's own words are not
/// put on the control beside it.
///
/// What a field does as a user types in it is held to
/// `AppKitTextFieldViewTests`, `AppKitTextEditorViewTests` and
/// `AppKitSearchFieldViewTests`, which drive these same registered views.
@MainActor
final class AppKitFieldRegistrationTests: XCTestCase {
    /// The registry realizes all three fields: the words each carries, the
    /// change each reports, and the members they take from the tiers they wear.
    @MainActor
    func testTheRegistryRealizesTheFields() {
        let realization = AppKitRegistrations.registry.realization

        XCTAssertTrue(realization.elements.isSuperset(of: ["TextField", "TextEditor", "SearchField"]))
        XCTAssertTrue(realization.members.contains(
            HostRealizedMember(element: "TextField", owner: "TextElement", member: "text")))
        XCTAssertTrue(realization.members.contains(
            HostRealizedMember(element: "TextField", owner: "TextInput", member: "textChanged")))
        XCTAssertTrue(realization.members.contains(
            HostRealizedMember(element: "TextField", owner: "SubmitElement", member: "submitted")))
        XCTAssertTrue(realization.members.contains(
            HostRealizedMember(element: "TextEditor", owner: "TextEditor", member: "growsWithText")))
        XCTAssertTrue(realization.members.contains(
            HostRealizedMember(element: "SearchField", owner: "PlaceholderElement", member: "placeholder")))
    }

    /// `AttachmentDirection.in` says the host writes the value and this side only reads
    /// it back - a field fed from the platform. Text described beside such a
    /// binding is not written onto the control: the control is the source.
    @MainActor
    func testAFieldWhoseTextIsCarriedInIsNotWrittenFromTheTree() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }

        var entry = HostPatch(id: .named("entry"), type: .textField)
        entry.properties[.text] = .string("from the tree")
        entry.driven = .replace([
            .text: HostStateAttachment(state: handMadeState(5), direction: .in, door: .text, laneKind: nil),
        ])
        host.applyForTesting(tree(entry))

        let view = try XCTUnwrap(
            host.viewForTesting(id: .named("entry")) as? AppKitTextFieldView)

        XCTAssertEqual(
            view.textField.stringValue, "",
            "a text carried in is the host's to write, and the tree's words are not put over it")
    }

    /// The other side of the same rule: where nothing carries the text, the
    /// tree's words ARE the field's, and a later patch that changes them
    /// reaches the control.
    @MainActor
    func testAFieldNothingCarriesTakesTheTreesWords() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }

        var entry = HostPatch(id: .named("entry"), type: .textField)
        entry.properties[.text] = .string("Ada")
        host.applyForTesting(tree(entry))

        let view = try XCTUnwrap(
            host.viewForTesting(id: .named("entry")) as? AppKitTextFieldView)
        XCTAssertEqual(view.textField.stringValue, "Ada")

        var renamed = HostPatch(id: .named("entry"), type: .textField)
        renamed.properties[.text] = .string("Grace")
        host.applyForTesting(changedTree(renamed))

        XCTAssertEqual(view.textField.stringValue, "Grace")
    }

    /// A field takes the members of the tiers it wears - its placeholder, and
    /// whether it is a password, read only, or enabled.
    @MainActor
    func testAFieldTakesTheMembersOfTheTiersItWears() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }

        var entry = HostPatch(id: .named("entry"), type: .textField)
        entry.properties[.placeholder] = .string("Name")
        entry.properties[.isPassword] = .bool(true)
        entry.properties[.isEnabled] = .bool(false)
        host.applyForTesting(tree(entry))

        let view = try XCTUnwrap(
            host.viewForTesting(id: .named("entry")) as? AppKitTextFieldView)

        XCTAssertEqual(view.textField.placeholderString, "Name")
        XCTAssertTrue(view.isSecure, "a password field swaps in the secure native field")
        XCTAssertFalse(view.textField.isEnabled)
    }

    /// A search field's words reach it the same way, through the same members.
    @MainActor
    func testASearchFieldTakesItsWordsAndPlaceholder() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }

        var search = HostPatch(id: .named("search"), type: .searchField)
        search.properties[.text] = .string("alpha")
        search.properties[.placeholder] = .string("Search")
        host.applyForTesting(tree(search))

        let view = try XCTUnwrap(
            host.viewForTesting(id: .named("search")) as? AppKitSearchFieldView)

        XCTAssertEqual(view.textField.stringValue, "alpha")
        XCTAssertEqual(view.textField.placeholderString, "Search")
    }
}
#endif
