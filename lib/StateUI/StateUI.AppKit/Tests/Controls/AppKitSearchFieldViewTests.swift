// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
import StateUIConformance
import XCTest

@MainActor
final class AppKitSearchFieldViewTests: XCTestCase {
    /// A colored placeholder stands and is set as the search's words would be: centered where they are, at their
    /// size.
    @MainActor
    func testAColoredPlaceholderStandsAsTheWordsWould() throws {
        let search = AppKitSearchWordsField()
        search.frame = NSRect(x: 0, y: 0, width: 300, height: 44)
        search.apply(
            text: "", writeText: true, placeholder: "WWW", placeholderColor: .red, foregroundColor: .textColor,
            backgroundColor: .white, font: .systemFont(ofSize: 22), horizontalAlignment: .center, enabled: true,
            readOnly: false, maximumLength: nil, traits: InputTraits(spellChecked: false, predicted: false, purpose: nil), cursorPosition: nil,
            selectionLength: nil, writeSelection: false)
        search.layoutSubtreeIfNeeded()

        let ink = try XCTUnwrap(try inkBounds(of: search, where: isRed), "the placeholder is drawn")
        XCTAssertGreaterThan(ink.minX, 90, "centered, not at the leading edge")
        XCTAssertGreaterThan(ink.height, 14, "at the search's 22 points")
    }

    @MainActor
    func testSearchUsesNativeFieldProperties() {
        let search = AppKitSearchWordsField()

        search.apply(
            text: "Ada",
            writeText: true,
            placeholder: "Search",
            placeholderColor: .secondaryLabelColor,
            foregroundColor: .systemPurple,
            backgroundColor: .windowBackgroundColor,
            font: .systemFont(ofSize: 15),
            horizontalAlignment: .center,
            enabled: false,
            readOnly: true,
            maximumLength: 12,
            traits: InputTraits(spellChecked: false, predicted: false, purpose: nil),
            cursorPosition: nil,
            selectionLength: nil,
            writeSelection: false)

        XCTAssertEqual(search.stringValue, "Ada")
        XCTAssertEqual(search.placeholderStringForTesting, "Search")
        XCTAssertEqual(search.font?.pointSize, 15)
        XCTAssertEqual(search.alignment, .center)
        XCTAssertFalse(search.isEnabled)
        XCTAssertFalse(search.isEditable)
        XCTAssertEqual(search.maximumLength, 12)
        XCTAssertTrue(search.sendsWholeSearchString)
    }

    @MainActor
    func testStateWriteIsSilentWhileUserTextAndSubmitAreSeparate() {
        let search = AppKitSearchWordsField()
        var texts: [String] = []
        var submits = 0
        search.onTextChanged = { texts.append($0) }
        search.onSubmitted = { submits += 1 }

        search.apply(
            text: "tree",
            writeText: true,
            placeholder: nil,
            placeholderColor: nil,
            foregroundColor: .labelColor,
            backgroundColor: nil,
            font: .systemFont(ofSize: 13),
            horizontalAlignment: nil,
            enabled: true,
            readOnly: false,
            maximumLength: 4,
            traits: InputTraits(spellChecked: true, predicted: true, purpose: nil),
            cursorPosition: nil,
            selectionLength: nil,
            writeSelection: false)
        XCTAssertTrue(texts.isEmpty)
        XCTAssertEqual(submits, 0)

        search.typeForTesting("reader")
        search.submitForTesting()

        XCTAssertEqual(search.stringValue, "read")
        XCTAssertEqual(texts, ["read"])
        XCTAssertEqual(submits, 1)
    }

    /// A field given a color stands in its bezel's shape filled with it - the search field's capsule, the text
    /// field's rounded box - with no bezel to draw its own ground over the color, and no square under it.
    @MainActor
    func testAFieldsBackgroundFillsItsShape() throws {
        let host = AppKitRuntime.running {
            VStack {
                TextField("Ada").kind(.search).background(.red)
                TextField("Ada").background(.red)
            }
        }
        defer { host.finish() }
        let search = try XCTUnwrap(host.nativeViews(AppKitSearchFieldView.self).first).search
        let field = try XCTUnwrap(host.nativeViews(AppKitTextFieldView.self).first)

        search.layoutSubtreeIfNeeded()
        field.layoutSubtreeIfNeeded()
        let red = NSColor(red: 1, green: 0, blue: 0, alpha: 1)
        XCTAssertEqual(search.fill, red)
        XCTAssertEqual(search.layer?.cornerRadius, search.bounds.height / 2, "the search field's capsule")
        XCTAssertFalse(search.isBezeled, "AppKit's bezel would draw its own ground over the color")
        XCTAssertEqual(field.fill, red)
        XCTAssertEqual(field.layer?.cornerRadius, AppKitTextEditorView.cornerRadius, "the text field's rounded box")
        XCTAssertFalse(field.textField.isBezeled, "AppKit's bezel would draw its own ground over the color")
        XCTAssertGreaterThan(field.textField.frame.minX, 0, "its words set in from the box's edge")
    }

    /// A search field's font family reaches its native field.
    @MainActor
    func testASearchFieldsFontFamilyComesThroughTheHost() throws {
        let host = AppKitRuntime.running { TextField("Ada").kind(.search).fontFamily("Menlo") }
        defer { host.finish() }
        let search = try XCTUnwrap(host.nativeViews(AppKitSearchFieldView.self).first).search

        XCTAssertEqual(search.font?.familyName, "Menlo")
    }

    /// A read-only search field keeps its text selectable and unchangeable,
    /// and its spell check and word prediction reach the native field and the
    /// editor the user types into. A field that says nothing keeps all
    /// three on.
    @MainActor
    func testASearchFieldsEditingSettingsComeThroughTheHost() throws {
        let host = AppKitRuntime.running {
            VStack {
                TextField("Plain").kind(.search)
                TextField("Kept").kind(.search).isReadOnly(true)
                TextField("Checked").kind(.search).isSpellCheckEnabled(true)
                TextField("Unchecked").kind(.search).isSpellCheckEnabled(false).isTextPredictionEnabled(false)
            }
        }
        defer { host.finish() }
        let fields = host.nativeViews(AppKitSearchFieldView.self).map(\.search)
        XCTAssertEqual(fields.count, 4)
        guard fields.count == 4 else { return }

        XCTAssertEqual(fields.map { $0.isEditable }, [true, false, true, true])
        XCTAssertTrue(fields[1].isSelectable)
        XCTAssertEqual(
            fields.map { $0.isAutomaticTextCompletionEnabled }, [true, true, true, false])
        XCTAssertTrue(try editorChecksSpelling(whileTypingIn: fields[0]))
        XCTAssertTrue(try editorChecksSpelling(whileTypingIn: fields[2]))
        XCTAssertFalse(try editorChecksSpelling(whileTypingIn: fields[3]))
    }

    /// Return in a search field reaches the page's `onSubmitted`.
    @MainActor
    func testReturnInASearchFieldReachesItsSubmitHandler() throws {
        let submitted = Received<String>()
        let host = AppKitRuntime.running {
            TextField("Ada").kind(.search).onSubmitted { submitted.values.append("submitted") }
        }
        defer { host.finish() }
        let search = try XCTUnwrap(host.nativeViews(AppKitSearchFieldView.self).first).search

        try pressReturn(in: search)

        XCTAssertEqual(submitted.values, ["submitted"])
    }

    /// What a user types reaches the page's `onTextChanged` handler, the
    /// field's whole text each time.
    @MainActor
    func testTypingInASearchFieldReachesItsTextHandler() throws {
        let texts = Received<String>()
        let host = AppKitRuntime.running {
            TextField("").kind(.search).onTextChanged { texts.values.append($0) }
        }
        defer { host.finish() }
        let search = try XCTUnwrap(host.nativeViews(AppKitSearchFieldView.self).first).search

        search.typeForTesting("a")
        search.typeForTesting("ad")

        XCTAssertEqual(texts.values, ["a", "ad"])
    }
}

#endif
