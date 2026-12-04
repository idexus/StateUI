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

    /// A SEARCH HIDING ITS WORDS STANDS AS AppKit's SECURE FIELD, AND AS THE SAME SEARCH FIELD AGAIN: its words and
    /// the keyboard carried over each way, and a placeholder given while hidden standing on the search field after.
    @MainActor
    func testAHiddenSearchIsTheSecureFieldAndTheSameSearchFieldAgain() throws {
        let hidden = State(wrappedValue: false)
        let hint = State(wrappedValue: "Find")
        let host = AppKitRuntime.running {
            VStack { TextField("kot").kind(.search).isPassword(hidden.projectedValue).placeholder(hint.wrappedValue) }
        }
        defer { host.finish() }
        let holder = try XCTUnwrap(host.nativeViews(AppKitSearchFieldView.self).first)
        let search = holder.search
        XCTAssertTrue(holder.textField === search, "AppKit's search field")
        let window = try XCTUnwrap(holder.window)
        XCTAssertTrue(window.makeFirstResponder(search))

        hidden.wrappedValue = true
        settle(host) { holder.textField is NSSecureTextField }
        XCTAssertTrue(holder.textField is NSSecureTextField, "AppKit's secure field")
        XCTAssertTrue(search.isHidden, "the search field set aside, hidden")
        XCTAssertEqual(holder.textField.stringValue, "kot", "its words kept")
        XCTAssertTrue(AppKitFocus.holds(holder, window.firstResponder), "the keyboard kept")

        hint.wrappedValue = "Look up"
        settle(host) { holder.textField.placeholderString == "Look up" }
        hidden.wrappedValue = false
        settle(host) { holder.textField === search }
        XCTAssertTrue(holder.textField === search, "the same search field again")
        XCTAssertEqual(search.stringValue, "kot")
        XCTAssertEqual(search.placeholderStringForTesting, "Look up", "what changed while hidden")
        XCTAssertTrue(AppKitFocus.holds(holder, window.firstResponder), "the keyboard kept again")
    }

    /// A SEARCH SHOWN AGAIN STANDS AS IT STOOD: the search field never leaves its holder - hidden while the secure
    /// field stands - so it comes back drawn and placed as it was, where AppKit draws one put back otherwise.
    @MainActor
    func testASearchShownAgainStandsAsItStood() throws {
        let hidden = State(wrappedValue: false)
        let host = AppKitRuntime.running {
            VStack { TextField("kot").kind(.search).isPassword(hidden.projectedValue).background(.white) }
        }
        defer { host.finish() }
        let holder = try XCTUnwrap(host.nativeViews(AppKitSearchFieldView.self).first)
        let search = holder.search
        settle(host) { search.frame.width > 100 }
        holder.window?.contentView?.layoutSubtreeIfNeeded()
        let before = search.accessibilityFrame()
        XCTAssertTrue(search.superview === holder)

        hidden.wrappedValue = true
        settle(host) { holder.textField is NSSecureTextField }
        XCTAssertTrue(search.superview === holder, "the search field stays in its holder")
        hidden.wrappedValue = false
        settle(host) { holder.textField === search }
        holder.window?.contentView?.layoutSubtreeIfNeeded()
        XCTAssertEqual(search.accessibilityFrame(), before, "placed as it stood")
        XCTAssertFalse(search.isHidden)
    }

    /// A HIDDEN SEARCH TAKES THE KEYBOARD IN ITS SECURE FIELD: the handle's focus while the words are hidden reaches
    /// the secure field standing, not the search field hidden beside it, and what is typed there is heard; the focus
    /// heard once as it comes, and nothing as the words hide and show around it.
    @MainActor
    func testAHiddenSearchTakesTheKeyboardInItsSecureField() throws {
        let hidden = State(wrappedValue: false)
        let heard = Received<String>()
        let host = AppKitRuntime.running { HiddenSearch(hidden: hidden, heard: heard) }
        defer { host.finish() }
        let holder = try XCTUnwrap(host.nativeViews(AppKitSearchFieldView.self).first)
        let focus = try XCTUnwrap(host.nativeViews(AppKitButtonView.self).first)

        hidden.wrappedValue = true
        settle(host) { holder.textField is NSSecureTextField }
        focus.clickForTesting()
        settle(host) { heard.values.contains("took") }
        XCTAssertEqual(heard.values, ["focused true", "took"], "the act answered, the focus heard once")
        XCTAssertNotNil(holder.textField.currentEditor(), "the secure field holds the keyboard")
        XCTAssertNil(holder.search.currentEditor(), "not the search field hidden beside it")

        (holder.textField.superview as? AppKitTextFieldView)?.typeForTesting("kot")
        settle(host) { heard.values.contains("typed kot") }
        XCTAssertEqual(heard.values.last, "typed kot", "what is typed there is heard")

        hidden.wrappedValue = false
        settle(host) { holder.textField === holder.search }
        settle(host) { false }
        XCTAssertEqual(heard.values.filter { $0.hasPrefix("focused") }, ["focused true"], "the swap heard by nobody")
        XCTAssertNotNil(holder.search.currentEditor(), "the keyboard carried back")
    }

    /// A FIELD THAT LEFT REPORTS NOTHING: the search field set aside, and the secure field let go after it, say no
    /// edit and no submission however they are called.
    @MainActor
    func testAFieldThatLeftTheHolderReportsNothing() throws {
        let hidden = State(wrappedValue: false)
        let heard = Received<String>()
        let host = AppKitRuntime.running {
            VStack {
                TextField("kot").kind(.search).isPassword(hidden.projectedValue)
                    .onTextChanged { heard.values.append($0) }.onSubmitted { heard.values.append("submitted") }
            }
        }
        defer { host.finish() }
        let holder = try XCTUnwrap(host.nativeViews(AppKitSearchFieldView.self).first)
        let search = holder.search

        hidden.wrappedValue = true
        settle(host) { holder.textField is NSSecureTextField }
        let secure = try XCTUnwrap(holder.textField.superview as? AppKitTextFieldView)
        search.typeForTesting("set aside")
        search.submitForTesting()
        XCTAssertEqual(heard.values, [], "the search field set aside says nothing")

        hidden.wrappedValue = false
        settle(host) { holder.textField === search }
        secure.typeForTesting("let go")
        secure.submitted(secure.textField)
        XCTAssertEqual(heard.values, [], "the secure field let go says nothing")

        search.typeForTesting("dom")
        XCTAssertEqual(heard.values, ["dom"], "the field standing is heard")
    }

    /// A SEARCH FIELD SAYING NOTHING OF ITS BUTTON KEEPS THE PLATFORM'S: AppKit's cancel button; told not to, none; the
    /// word taken back, the platform's again.
    @MainActor
    func testASearchFieldSayingNothingOfItsButtonKeepsThePlatforms() throws {
        let says = State<Bool?>(wrappedValue: nil)
        let host = AppKitRuntime.running {
            VStack {
                if let shows = says.wrappedValue {
                    TextField("tea").kind(.search).showsClearButton(shows).id("search")
                } else {
                    TextField("tea").kind(.search).id("search")
                }
            }
        }
        defer { host.finish() }
        let search = try XCTUnwrap(host.nativeViews(AppKitSearchFieldView.self).first).search
        let cell = try XCTUnwrap(search.cell as? NSSearchFieldCell)
        XCTAssertNotNil(cell.cancelButtonCell, "the platform's own")

        says.wrappedValue = false
        settle(host) { cell.cancelButtonCell == nil }
        XCTAssertNil(cell.cancelButtonCell, "told not to")

        says.wrappedValue = nil
        settle(host) { cell.cancelButtonCell != nil }
        XCTAssertNotNil(cell.cancelButtonCell, "the word taken back")
    }

    /// THE BUTTON THAT EMPTIES A SEARCH IS DRAWN AS IT IS TOLD: AppKit's own at the search's end while it holds
    /// words; taken away, nothing is drawn there; given back, drawn again.
    @MainActor
    func testTheButtonThatEmptiesASearchIsDrawnAsItIsTold() throws {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 240, height: 50), styleMask: [.titled],
            backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        let search = AppKitSearchWordsField()
        search.frame = NSRect(x: 10, y: 10, width: 220, height: 30)
        window.contentView?.addSubview(search)
        search.apply(
            text: "tea", writeText: true, placeholder: nil, placeholderColor: nil, foregroundColor: .red,
            backgroundColor: nil, font: .systemFont(ofSize: 13), horizontalAlignment: nil, enabled: true,
            readOnly: false, maximumLength: nil, traits: InputTraits(spellChecked: false, predicted: false, purpose: nil),
            cursorPosition: nil, selectionLength: nil, writeSelection: false)
        let cell = try XCTUnwrap(search.cell as? NSSearchFieldCell)
        let place = cell.cancelButtonRect(forBounds: search.bounds).insetBy(dx: 2, dy: 2)
        XCTAssertGreaterThan(place.width, 4, "where AppKit draws the button")
        // What is drawn where the button stands, pixel by pixel: whatever the theme, the button's leaving changes it.
        let drawn = { () throws -> [NSColor?] in
            let bitmap = try XCTUnwrap(search.bitmapImageRepForCachingDisplay(in: search.bounds))
            search.cacheDisplay(in: search.bounds, to: bitmap)
            let scale = CGFloat(bitmap.pixelsWide) / search.bounds.width
            var pixels: [NSColor?] = []
            for x in Int(place.minX * scale)..<Int(place.maxX * scale) {
                for y in Int((search.bounds.height - place.maxY) * scale)..<Int((search.bounds.height - place.minY) * scale) {
                    pixels.append(bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB))
                }
            }
            return pixels
        }
        func differing(_ one: [NSColor?], _ other: [NSColor?]) -> Int {
            zip(one, other).filter { pair in
                guard let a = pair.0, let b = pair.1 else { return (pair.0 == nil) != (pair.1 == nil) }
                return abs(a.redComponent - b.redComponent) + abs(a.greenComponent - b.greenComponent)
                    + abs(a.blueComponent - b.blueComponent) + abs(a.alphaComponent - b.alphaComponent) > 0.3
            }.count
        }
        let shown = try drawn()

        search.setShowsClearButton(false)
        let gone = try drawn()
        XCTAssertGreaterThan(differing(shown, gone), 20, "the button no longer drawn where it stood")

        search.setShowsClearButton(true)
        XCTAssertLessThan(differing(shown, try drawn()), 5, "drawn again as before")
    }

    /// Pumps until `done` holds: a state written renders on the next pump.
    @MainActor
    private func settle(_ host: AppKitRuntime, until done: () -> Bool) {
        for _ in 0..<150 {
            guard !done() else { break }
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01))
            host.runtime.pump.turn()
        }
    }
}

/// A search field hidden by a state, a button focusing it through its handle, and what the page heard: the focus,
/// the act's answer and the words typed.
private struct HiddenSearch: View {
    let hidden: State<Bool>
    let heard: Received<String>
    @State private var search = Control<TextField>()

    var body: some View {
        VStack {
            Button("Focus").onClicked(policy: .ignoreWhileRunning) {
                if try await search.focus() { heard.values.append("took") }
            }
            TextField("").kind(.search).isPassword(hidden.projectedValue)
                .onEvent(FocusElementContract.isFocusedChanged) { heard.values.append("focused \($0)") }
                .onTextChanged { heard.values.append("typed \($0)") }
                .control(search)
        }
    }
}

#endif
