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
final class AppKitTextEditorViewTests: XCTestCase {
    /// An editor's placeholder stands across it where the words would: centered where they are.
    @MainActor
    func testThePlaceholderStandsAsTheWordsWould() throws {
        let editor = AppKitTextEditorView()
        editor.frame = NSRect(x: 0, y: 0, width: 300, height: 80)
        editor.apply(
            text: "", writeText: true, placeholder: "WWW", placeholderColor: .red, foregroundColor: .textColor,
            backgroundColor: .white, font: .systemFont(ofSize: 22), horizontalAlignment: .center, enabled: true,
            readOnly: false, maximumLength: nil, traits: InputTraits(spellChecked: false, predicted: false, purpose: nil), selection: nil, writeSelection: false, growsWithText: false)
        editor.layoutSubtreeIfNeeded()

        let ink = try XCTUnwrap(try inkBounds(of: editor, where: isRed), "the placeholder is drawn")
        XCTAssertGreaterThan(ink.minX, 90, "centered, not at the leading edge")
    }

    /// AN EDITOR WITH NO ROOM YET ASKS NOTHING IMPOSSIBLE OF AUTO LAYOUT: its placeholder's edges give way until the
    /// editor has a width, then stand in from both its sides.
    @MainActor
    func testThePlaceholderAsksNothingImpossibleOfAnEditorWithNoRoom() throws {
        let editor = AppKitTextEditorView(frame: .zero)
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 400, height: 300), styleMask: [], backing: .buffered, defer: true)
        let ground = NSView(frame: NSRect(x: 0, y: 0, width: 400, height: 300))
        window.contentView = ground
        ground.addSubview(editor)
        window.layoutIfNeeded()
        let words = try XCTUnwrap(editor.subviews.first { $0 is NSTextField })
        let sides = editor.constraints.filter { ($0.firstItem === words) && [.leading, .trailing].contains($0.firstAttribute) }
        XCTAssertEqual(sides.count, 2)
        XCTAssertEqual(sides.filter { $0.priority == .required }.count, 1, "both its edges hold at a width of nothing")

        editor.frame = NSRect(x: 0, y: 0, width: 200, height: 80)
        window.layoutIfNeeded()
        XCTAssertEqual(words.frame.minX, 200 - words.frame.maxX, accuracy: 0.5)
    }

    @MainActor
    func testEditorUsesNativeMultilineTextViewAndScrollView() {
        let editor = AppKitTextEditorView()

        editor.apply(
            text: "First\nSecond",
            writeText: true,
            placeholder: "Notes",
            placeholderColor: .secondaryLabelColor,
            foregroundColor: .systemPurple,
            backgroundColor: .textBackgroundColor,
            font: .systemFont(ofSize: 16),
            horizontalAlignment: .center,
            enabled: true,
            readOnly: false,
            maximumLength: 20,
            traits: InputTraits(spellChecked: false, predicted: false, purpose: nil),
            selection: nil,
            writeSelection: false,
            growsWithText: false)

        XCTAssertEqual(editor.textView.string, "First\nSecond")
        XCTAssertEqual(editor.textView.font?.pointSize, 16)
        XCTAssertEqual(editor.textView.alignment, .center)
        XCTAssertTrue(editor.textView.isEditable)
        XCTAssertTrue(editor.scrollView.hasVerticalScroller)
        XCTAssertEqual(editor.maximumLength, 20)
        XCTAssertEqual(editor.placeholderForTesting, "Notes")
    }

    @MainActor
    func testGrowingEditorDisablesItsOwnVerticalScroller() {
        let editor = AppKitTextEditorView()
        apply(editor, text: "One\nTwo\nThree", growsWithText: true)

        XCTAssertFalse(editor.scrollView.hasVerticalScroller)
        XCTAssertGreaterThan(editor.intrinsicContentSize.height, 0)
    }

    @MainActor
    func testProgramWriteIsSilentAndUserTypingIsCapped() {
        let editor = AppKitTextEditorView()
        var texts: [String] = []
        editor.onTextChanged = { texts.append($0) }
        apply(editor, text: "tree", maximumLength: 5)
        XCTAssertTrue(texts.isEmpty)

        editor.typeForTesting("reader")

        XCTAssertEqual(editor.textView.string, "reade")
        XCTAssertEqual(texts, ["reade"])
    }

    /// An editor's font family reaches its native text view.
    @MainActor
    func testATextEditorsFontFamilyComesThroughTheHost() throws {
        let host = AppKitRuntime.running { TextEditor("Ada").font(.family("Menlo")) }
        defer { host.finish() }
        let editor = try XCTUnwrap(host.nativeViews(AppKitTextEditorView.self).first)

        XCTAssertEqual(editor.textView.font?.familyName, "Menlo")
    }

    /// A read-only editor cannot be changed, and an editor's spell check and
    /// word prediction reach its native text view. An editor that says
    /// nothing keeps all three on.
    @MainActor
    func testATextEditorsEditingSettingsComeThroughTheHost() throws {
        let host = AppKitRuntime.running {
            VStack {
                TextEditor("Plain")
                TextEditor("Set")
                    .isReadOnly(true)
                    .isSpellCheckEnabled(false)
                    .isTextPredictionEnabled(false)
            }
        }
        defer { host.finish() }
        let texts = host.nativeViews(AppKitTextEditorView.self).map { $0.textView }

        XCTAssertEqual(texts.map { $0.isEditable }, [true, false])
        XCTAssertEqual(texts.map { $0.isContinuousSpellCheckingEnabled }, [true, false])
        XCTAssertEqual(texts.map { $0.isAutomaticTextCompletionEnabled }, [true, false])
    }

    /// What a user types reaches the page's `onTextChanged` handler, the
    /// editor's whole text each time.
    @MainActor
    func testTypingInATextEditorReachesItsTextHandler() throws {
        let texts = Received<String>()
        let host = AppKitRuntime.running {
            TextEditor("").onTextChanged { texts.values.append($0) }
        }
        defer { host.finish() }
        let editor = try XCTUnwrap(host.nativeViews(AppKitTextEditorView.self).first)

        editor.typeForTesting("a")
        editor.typeForTesting("ab")

        XCTAssertEqual(texts.values, ["a", "ab"])
    }

    @MainActor
    private func apply(
        _ editor: AppKitTextEditorView,
        text: String?,
        maximumLength: Int? = nil,
        growsWithText: Bool = false
    ) {
        editor.apply(
            text: text,
            writeText: true,
            placeholder: nil,
            placeholderColor: nil,
            foregroundColor: .labelColor,
            backgroundColor: nil,
            font: .systemFont(ofSize: 13),
            horizontalAlignment: nil,
            enabled: true,
            readOnly: false,
            maximumLength: maximumLength,
            traits: InputTraits(spellChecked: true, predicted: true, purpose: nil),
            selection: nil,
            writeSelection: false,
            growsWithText: growsWithText)
    }
}

#endif
