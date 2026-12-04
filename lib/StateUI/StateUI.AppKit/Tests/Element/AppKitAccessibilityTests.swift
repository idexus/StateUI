// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
import XCTest

@MainActor
final class AppKitAccessibilityTests: XCTestCase {
    @MainActor
    func testAuthoredIdentityWordsAndHeadingReachTheNativeElement() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        var label = HostPatch(id: .named("heading"), type: .text)
        label.properties = [
            .text: .string("Visible title"),
            .accessibilityIdentifier: .string("semantics.heading"),
            .accessibilityLabel: .string("Accessible title"),
            .accessibilityHint: .string("Opens the section"),
            .accessibilityHeading: .enumeration(2),
        ]

        host.applyForTesting(tree(label))

        let native = try XCTUnwrap(host.viewForTesting(id: .named("heading")))
        XCTAssertEqual(native.accessibilityIdentifier(), "semantics.heading")
        XCTAssertEqual(native.accessibilityLabel(), "Accessible title")
        XCTAssertEqual(native.accessibilityHelp(), "Opens the section")
        XCTAssertEqual(
            native.accessibilityRole(),
            NSAccessibility.Role(rawValue: "AXHeading"))
        XCTAssertTrue(native.isAccessibilityElement())
    }

    @MainActor
    func testClearingAuthoredSemanticsRestoresTheNativeDefaults() throws {
        let untouched = AppKitShapeView(kind: .rectangle)
        let originalIdentifier = untouched.accessibilityIdentifier()
        let originalLabel = untouched.accessibilityLabel()
        let originalHelp = untouched.accessibilityHelp()
        let originalRole = untouched.accessibilityRole()
        let originalElement = untouched.isAccessibilityElement()
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        var box = HostPatch(id: .named("box"), type: .rectangle)
        box.properties = [
            .accessibilityIdentifier: .string("decoration"),
            .accessibilityLabel: .string("Temporary"),
            .accessibilityHint: .string("Temporary hint"),
            .accessibilityHeading: .enumeration(1),
            .accessibilityPresence: AccessibilityPresence.element.memberValue,
        ]
        host.applyForTesting(tree(box))
        let native = try XCTUnwrap(host.viewForTesting(id: .named("box")))

        var cleared = HostPatch(id: .named("box"), type: .rectangle)
        cleared.clearedProperties = [
            .accessibilityIdentifier,
            .accessibilityLabel,
            .accessibilityHint,
            .accessibilityHeading,
            .accessibilityPresence,
        ]
        host.applyForTesting(changedTree(cleared))

        XCTAssertEqual(native.accessibilityIdentifier(), originalIdentifier)
        XCTAssertEqual(native.accessibilityLabel(), originalLabel)
        XCTAssertEqual(native.accessibilityHelp(), originalHelp)
        XCTAssertEqual(native.accessibilityRole(), originalRole)
        XCTAssertEqual(native.isAccessibilityElement(), originalElement)
    }

    @MainActor
    func testExplicitExclusionWinsOverWordsAndCanHideAWholeNativeSubtree() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        var child = HostPatch(id: .named("child"), type: .text)
        child.properties[.text] = .string("Skipped child")
        var stack = HostPatch(id: .named("stack"), type: .stack)
        stack.properties = [
            .accessibilityLabel: .string("Skipped panel"),
            .accessibilityPresence: AccessibilityPresence.hiddenWithContents.memberValue,
        ]
        stack.children = .arranged([child])

        host.applyForTesting(tree(stack))

        let native = try XCTUnwrap(host.viewForTesting(id: .named("stack")))
        XCTAssertFalse(native.isAccessibilityElement())
        XCTAssertEqual(native.accessibilityChildren()?.count, 0)
    }

    @MainActor
    func testAViewThatAnswersATapIsPressedByAssistiveTechnology() throws {
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false)
        defer { host.finish() }
        var caption = HostPatch(id: .named("caption"), type: .text)
        caption.properties[.text] = .string("Motion")
        caption.events = .replace([.tapped: 301])
        var card = HostPatch(id: .named("card"), type: .stack)
        card.properties[.accessibilityLabel] = .string("Motion sample")
        card.events = .replace([.tapped: 300])
        card.children = .arranged([caption])

        host.applyForTesting(tree(card))

        let nativeCard = try XCTUnwrap(host.viewForTesting(id: .named("card")))
        let nativeCaption = try XCTUnwrap(host.viewForTesting(id: .named("caption")))
        XCTAssertTrue(nativeCard.isAccessibilityElement())
        XCTAssertEqual(nativeCard.accessibilityRole(), .button)
        XCTAssertTrue(nativeCard.accessibilityPerformPress())
        XCTAssertTrue(nativeCaption.accessibilityPerformPress())

        var plain = HostPatch(id: .named("card"), type: .stack)
        plain.events = .replace([:])
        host.applyForTesting(changedTree(plain))

        XCTAssertFalse(nativeCard.accessibilityPerformPress())
        XCTAssertNotEqual(nativeCard.accessibilityRole(), .button)
    }

    @MainActor
    func testAButtonIsAButtonToAssistiveTechnologyWithOrWithoutAuthoredWords() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        var captioned = HostPatch(id: .named("captioned"), type: .button)
        captioned.properties = [
            .text: .string("Save"),
            .accessibilityIdentifier: .string("save"),
        ]
        var described = HostPatch(id: .named("described"), type: .button)
        described.properties = [
            .icon: .string("favorite.png"),
            .accessibilityIdentifier: .string("semantics.described"),
            .accessibilityLabel: .string("Add to favorites"),
        ]
        var stack = HostPatch(id: .named("stack"), type: .stack)
        stack.children = .arranged([captioned, described])

        host.applyForTesting(tree(stack))

        // What assistive technology meets is what AppKit presents under the
        // stack - for a button, its cell - not whichever view the host made.
        let stackView = try XCTUnwrap(host.viewForTesting(id: .named("stack")))
        let save = try XCTUnwrap(presented("save", under: stackView))
        XCTAssertEqual(save.role, .button)
        let favorite = try XCTUnwrap(presented("semantics.described", under: stackView))
        XCTAssertEqual(favorite.role, .button)
        XCTAssertEqual(favorite.label, "Add to favorites")
    }

    @MainActor
    func testAWrappedControlCarriesItsWordsOnTheControlItWraps() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        func described(_ identifier: String, _ type: NodeType, _ words: String) -> HostPatch {
            var patch = HostPatch(id: .named(identifier), type: type)
            patch.properties = [
                .accessibilityIdentifier: .string(identifier),
                .accessibilityLabel: .string(words),
            ]
            return patch
        }
        var stack = HostPatch(id: .named("stack"), type: .stack)
        stack.children = .arranged([
            described("picker.size", .picker, "Size"),
            described("entry.name", .textField, "Name"),
            described("editor.notes", .textEditor, "Notes"),
        ])

        host.applyForTesting(tree(stack))

        let stackView = try XCTUnwrap(host.viewForTesting(id: .named("stack")))
        let expected: [(identifier: String, role: NSAccessibility.Role, words: String)] = [
            ("picker.size", .popUpButton, "Size"),
            ("entry.name", .textField, "Name"),
            ("editor.notes", .textArea, "Notes"),
        ]
        for control in expected {
            let element = try XCTUnwrap(
                presented(control.identifier, under: stackView), control.identifier)
            XCTAssertEqual(element.role, control.role, control.identifier)
            XCTAssertEqual(element.label, control.words, control.identifier)
        }
    }

    @MainActor
    func testAPasswordFieldKeepsItsWordsWhenItsNativeFieldIsReplaced() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        var entry = HostPatch(id: .named("entry"), type: .textField)
        entry.properties = [
            .text: .string(""),
            .accessibilityIdentifier: .string("entry.password"),
            .accessibilityLabel: .string("Password"),
        ]
        host.applyForTesting(tree(entry))

        var secure = HostPatch(id: .named("entry"), type: .textField)
        secure.properties[.isPassword] = .bool(true)
        host.applyForTesting(changedTree(secure))

        let field = try XCTUnwrap(host.viewForTesting(id: .named("entry")))
        let element = try XCTUnwrap(presented("entry.password", under: field))
        XCTAssertEqual(element.role, .textField)
        XCTAssertEqual(element.label, "Password")
    }

    /// A search field hiding its words keeps its name and identifier on the secure field standing in its place, and
    /// on the search field again once they show.
    @MainActor
    func testASearchFieldKeepsItsWordsAcrossTheSecureFieldStandingForIt() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        var search = HostPatch(id: .named("search"), type: .searchField)
        search.properties = [
            .text: .string(""),
            .accessibilityIdentifier: .string("search.query"),
            .accessibilityLabel: .string("Search the list"),
        ]
        host.applyForTesting(tree(search))

        var hidden = HostPatch(id: .named("search"), type: .searchField)
        hidden.properties[.isPassword] = .bool(true)
        host.applyForTesting(changedTree(hidden))
        let holder = try XCTUnwrap(host.viewForTesting(id: .named("search")) as? AppKitSearchFieldView)
        XCTAssertTrue(holder.textField is NSSecureTextField)
        let secure = try XCTUnwrap(presented("search.query", under: holder), "named while hidden")
        XCTAssertEqual(secure.label, "Search the list")

        var shown = HostPatch(id: .named("search"), type: .searchField)
        shown.properties[.isPassword] = .bool(false)
        host.applyForTesting(changedTree(shown))
        XCTAssertTrue(holder.textField === holder.search)
        let again = try XCTUnwrap(presented("search.query", under: holder), "named again")
        XCTAssertEqual(again.label, "Search the list")
    }

    @MainActor
    func testAHiddenViewIsNoElementAndAnUnhiddenContainerIsOne() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        var hidden = HostPatch(id: .named("hidden"), type: .rectangle)
        hidden.properties = [
            .accessibilityLabel: .string("Decoration"),
            .accessibilityPresence: AccessibilityPresence.hidden.memberValue,
        ]
        var shown = HostPatch(id: .named("shown"), type: .stack)
        shown.properties[.accessibilityPresence] = AccessibilityPresence.element.memberValue
        var stack = HostPatch(id: .named("stack"), type: .stack)
        stack.children = .arranged([hidden, shown])

        host.applyForTesting(tree(stack))

        // Words would make the box an element; hiding it wins.
        let hiddenView = try XCTUnwrap(host.viewForTesting(id: .named("hidden")))
        XCTAssertFalse(hiddenView.isAccessibilityElement())
        // A plain container is none by itself; saying it is not hidden brings it in.
        let shownView = try XCTUnwrap(host.viewForTesting(id: .named("shown")))
        XCTAssertTrue(shownView.isAccessibilityElement())
    }

    /// The element AppKit presents to assistive technology under `view` with
    /// this identifier - a view, or the cell a control is presented through -
    /// however deep AppKit nests it.
    @MainActor
    private func presented(
        _ identifier: String,
        under view: NSView
    ) -> (role: NSAccessibility.Role?, label: String?)? {
        for child in view.accessibilityChildren() ?? [] {
            if let cell = child as? NSCell, cell.accessibilityIdentifier() == identifier {
                return (cell.accessibilityRole(), cell.accessibilityLabel())
            }
            if let element = child as? NSView {
                if element.accessibilityIdentifier() == identifier {
                    return (element.accessibilityRole(), element.accessibilityLabel())
                }
                if let found = presented(identifier, under: element) {
                    return found
                }
            }
        }
        return nil
    }
}

#endif
