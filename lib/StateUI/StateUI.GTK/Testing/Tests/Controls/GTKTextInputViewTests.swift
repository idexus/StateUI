// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIGTK
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIGTK
@testable import StateUIGTKDriver
import StateUIConformance
import XCTest

/// A field and an editor sharing words a button rewrites, each telling what it hears.
private struct RewrittenPage: View {
    @State private var words = "one"
    let heard: Received<String>

    var body: some View {
        let heard = self.heard
        return VStack {
            TextField($words).onTextChanged { heard.values.append("field \($0)") }
            TextEditor($words).onTextChanged { heard.values.append("editor \($0)") }
            Button("Rewrite") { words = "two" }
        }
    }
}

@MainActor
final class GTKTextInputViewTests: XCTestCase {
    /// GNOME selects a field's words whole as it takes the focus: a caret or a selection the program put there stands
    /// over the field's first focus - and once the user has acted in the field, GNOME's own way stands.
    func testTheProgramsCaretOutlastsTheFieldsFirstFocus() throws {
        try onUIThread {
            let words = State(wrappedValue: "abcdefg")
            let host = GTKRuntime.running {
                VStack {
                    Button("First")
                    TextField(words.projectedValue).selection(TextSelection(start: 2, count: 3))
                }
            }
            let field = try XCTUnwrap(host.views(GTKTextFieldView.self).first)
            let editable = field.widget.opaque

            gtk_widget_grab_focus(field.widget)
            host.settle { false }

            var (start, end): (Int32, Int32) = (0, 0)
            _ = gtk_editable_get_selection_bounds(editable, &start, &end)
            XCTAssertEqual([start, end], [2, 5], "the program's selection, not GNOME's whole")
            gtk_editable_select_region(editable, 0, -1)
            gtk_widget_grab_focus(host.views(GTKButtonView.self)[0].widget)
            gtk_widget_grab_focus(field.widget)
            host.settle { false }
            _ = gtk_editable_get_selection_bounds(editable, &start, &end)
            XCTAssertEqual([start, end], [0, 7], "once the user has been there, GNOME's own")
        }
    }

    func testMovingOnlyTheSelectionBoundReportsTheNewRangeOnce() throws {
        try onUIThread {
            let words = State(wrappedValue: "A👩🏽‍💻BC")
            let range = State(wrappedValue: TextSelection(start: 0))
            let events = Received<TextSelection>()
            let host = GTKRuntime.running {
                VStack {
                    Button("First")
                    TextEditor(words.projectedValue).selection(range.projectedValue)
                        .onSelectionChanged { events.values.append($0) }
                }
            }
            let editor = try XCTUnwrap(host.views(GTKTextEditorView.self).first)
            let buffer = gtk_text_view_get_buffer(
                UnsafeMutablePointer<GtkTextView>(OpaquePointer(gtk_scrolled_window_get_child(editor.widget.opaque))))
            host.settle { gtk_widget_get_mapped(editor.widget) != 0 }
            range.wrappedValue = TextSelection(start: 0, count: 3)
            host.settle { gtk_text_buffer_get_has_selection(buffer) != 0 }
            XCTAssertTrue(events.values.isEmpty)
            let bound = gtk_text_buffer_get_selection_bound(buffer)
            var first = GtkTextIter()
            gtk_text_buffer_get_iter_at_offset(buffer, &first, 1)
            gtk_text_buffer_move_mark(buffer, bound, &first)
            var (left, right) = (GtkTextIter(), GtkTextIter())
            XCTAssertNotEqual(gtk_text_buffer_get_selection_bounds(buffer, &left, &right), 0)
            XCTAssertEqual(gtk_text_iter_get_offset(&left), 1)
            XCTAssertEqual(gtk_text_iter_get_offset(&right), Int32("A👩🏽‍💻B".unicodeScalars.count))
            let expected = TextSelection(start: 1, count: 2)
            host.settle { range.wrappedValue == expected && !events.values.isEmpty }
            XCTAssertEqual(range.wrappedValue, expected)
            XCTAssertEqual(events.values, [expected])
        }
    }

    /// A caret and a selection the tree puts in characters reach GTK in the scalars it counts: an emoji of several
    /// scalars is one character, so the character after it is selected whole, in a field and an editor alike.
    func testASelectionInCharactersReachesGTKInItsScalars() throws {
        try onUIThread {
            let words = State(wrappedValue: "👩🏽‍💻x")
            let host = GTKRuntime.running {
                VStack {
                    Button("First")
                    TextField(words.projectedValue).selection(TextSelection(start: 1, count: 1))
                    TextEditor(words.projectedValue).selection(TextSelection(start: 1, count: 1))
                }
            }
            let field = try XCTUnwrap(host.views(GTKTextFieldView.self).first)
            let editor = try XCTUnwrap(host.views(GTKTextEditorView.self).first)
            let after = Int32("👩🏽‍💻".unicodeScalars.count)

            var (start, end): (Int32, Int32) = (0, 0)
            _ = gtk_editable_get_selection_bounds(field.widget.opaque, &start, &end)
            XCTAssertEqual([start, end], [after, after + 1], "the x after the emoji, in the field")
            let buffer = gtk_text_view_get_buffer(
                UnsafeMutablePointer<GtkTextView>(OpaquePointer(gtk_scrolled_window_get_child(editor.widget.opaque))))
            var (from, to) = (GtkTextIter(), GtkTextIter())
            _ = gtk_text_buffer_get_selection_bounds(buffer, &from, &to)
            XCTAssertEqual(
                [gtk_text_iter_get_offset(&from), gtk_text_iter_get_offset(&to)], [after, after + 1], "in the editor")
        }
    }

    /// A mark typed after the letter it joins fits at the most characters allowed, as the two are one character; a
    /// letter of its own at the bound does not - in a field and an editor alike.
    func testAMarkJoiningTheLetterBeforeItFitsAtTheBound() throws {
        try onUIThread {
            let (fieldWords, editorWords) = (State(wrappedValue: "e"), State(wrappedValue: "e"))
            let host = GTKRuntime.running {
                VStack {
                    TextField(fieldWords.projectedValue).maximumLength(1)
                    TextEditor(editorWords.projectedValue).maximumLength(1)
                }
            }
            let field = try XCTUnwrap(host.views(GTKTextFieldView.self).first)
            let editor = try XCTUnwrap(host.views(GTKTextEditorView.self).first)
            XCTAssertEqual([field.text, editor.text], ["e", "e"])
            let text = try XCTUnwrap(gtk_editable_get_delegate(field.widget.opaque))
            let view = try XCTUnwrap(OpaquePointer(gtk_scrolled_window_get_child(editor.widget.opaque)))

            GTKTestHost.emit(text, "insert-at-cursor", words: "\u{301}")
            GTKTestHost.emit(view, "insert-at-cursor", words: "\u{301}")
            XCTAssertEqual([field.text, editor.text], ["e\u{301}", "e\u{301}"], "the mark joins the e")

            GTKTestHost.emit(text, "insert-at-cursor", words: "x")
            GTKTestHost.emit(view, "insert-at-cursor", words: "x")
            XCTAssertEqual([field.text, editor.text], ["e\u{301}", "e\u{301}"], "a letter of its own does not fit")
        }
    }

    /// An editor stated wider than GTK measures - in a scroller sideways, which bounds no width - stands, measured as
    /// wide as GTK measures.
    func testAnEditorWiderThanGTKMeasuresStands() {
        onUIThread {
            let host = GTKRuntime.running {
                ScrollView { TextEditor(State(wrappedValue: "Words").projectedValue).width(3_000_000_000) }
                    .orientations(.horizontal)
            }
            host.settle { (host.views(GTKTextEditorView.self).first?.laidOutFrame.height ?? 0) > 0 }

            XCTAssertGreaterThan(host.views(GTKTextEditorView.self).first?.laidOutFrame.height ?? 0, 0, "laid out")
        }
    }

    /// An editor stated wider than GTK measures, resting on its row's first baseline, stands: its baseline is
    /// measured as its height is.
    func testAnEditorWiderThanGTKMeasuresRestsOnABaseline() {
        onUIThread {
            let host = GTKRuntime.running {
                ScrollView {
                    HStack {
                        TextEditor(State(wrappedValue: "Words").projectedValue).width(3_000_000_000)
                            .alignment(vertical: .firstBaseline)
                    }
                }
                .orientations(.horizontal)
            }
            host.settle { (host.views(GTKTextEditorView.self).first?.laidOutFrame.height ?? 0) > 0 }

            XCTAssertGreaterThan(host.views(GTKTextEditorView.self).first?.laidOutFrame.height ?? 0, 0, "laid out")
        }
    }

    /// Typing stops at the most characters allowed - an emoji one character, whole or not at all - in a field and an
    /// editor alike.
    func testTypingStopsAtTheMostCharactersAllowed() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                VStack {
                    TextField(State(wrappedValue: "").projectedValue).maximumLength(2)
                    TextEditor(State(wrappedValue: "").projectedValue).maximumLength(2)
                }
            }
            let field = try XCTUnwrap(host.views(GTKTextFieldView.self).first)
            let editor = try XCTUnwrap(host.views(GTKTextEditorView.self).first)

            GTKTestHost.emit(gtk_editable_get_delegate(field.widget.opaque), "insert-at-cursor", words: "a👍🏽b")
            GTKTestHost.emit(
                OpaquePointer(gtk_scrolled_window_get_child(editor.widget.opaque)), "insert-at-cursor", words: "a👍🏽b")

            XCTAssertEqual(field.text, "a👍🏽")
            XCTAssertEqual(editor.text, "a👍🏽")
        }
    }

    /// What the user types stands in the field's case, and its state hears it so - in a field and an editor alike.
    func testTypedWordsStandInTheFieldsCase() throws {
        try onUIThread {
            let (upper, lower) = (State(wrappedValue: ""), State(wrappedValue: ""))
            let host = GTKRuntime.running {
                VStack {
                    TextField(upper.projectedValue).textCase(.uppercase)
                    TextEditor(lower.projectedValue).textCase(.lowercase)
                }
            }
            let field = try XCTUnwrap(host.views(GTKTextFieldView.self).first)
            let editor = try XCTUnwrap(host.views(GTKTextEditorView.self).first)

            GTKTestHost.emit(gtk_editable_get_delegate(field.widget.opaque), "insert-at-cursor", words: "Ada")
            GTKTestHost.emit(OpaquePointer(gtk_scrolled_window_get_child(editor.widget.opaque)), "insert-at-cursor", words: "Ada")
            host.settle { upper.wrappedValue == "ADA" && lower.wrappedValue == "ada" }

            XCTAssertEqual([field.text, editor.text], ["ADA", "ada"])
            XCTAssertEqual([upper.wrappedValue, lower.wrappedValue], ["ADA", "ada"])
        }
    }

    /// A field's placeholder, colored or not, stands across the field where its words do.
    func testAPlaceholderStandsWhereTheWordsDo() {
        onUIThread {
            let host = GTKRuntime.running {
                VStack {
                    TextField(State(wrappedValue: "").projectedValue).placeholder("Scan")
                        .placeholderColor(Color(hex: 0xFF0000)).textAlignment(horizontal: .center).width(300)
                    TextField(State(wrappedValue: "").projectedValue).placeholder("Name").textAlignment(horizontal: .end)
                        .width(300)
                }
            }
            host.layOut()
            // The placeholder is a label across the field's words; where its words stand in it is its alignment.
            let placed = host.views(GTKTextFieldView.self).map { field -> Float? in
                GTKTestHost.descendants(of: field.widget).first {
                    GTKTestHost.holds($0, gtk_label_get_type()) && gtk_widget_get_mapped($0) != 0
                }.map { gtk_label_get_xalign($0.opaque) }
            }
            XCTAssertEqual(placed, [0.5, 1], "the centered field's, the end-aligned field's")
        }
    }

    /// Words the program writes into a field or an editor stand there and are heard by nobody: only the user's are.
    func testTheProgramsWordsAreHeardByNobody() throws {
        try onUIThread {
            let heard = Received<String>()
            let host = GTKRuntime.running { RewrittenPage(heard: heard) }
            let field = try XCTUnwrap(host.views(GTKTextFieldView.self).first)
            let editor = try XCTUnwrap(host.views(GTKTextEditorView.self).first)

            try XCTUnwrap(host.views(GTKButtonView.self).first).click()
            host.settle { field.text == "two" && editor.text == "two" }

            XCTAssertEqual([field.text, editor.text], ["two", "two"])
            XCTAssertEqual(heard.values, [], "heard by nobody")
        }
    }

    /// A field takes words as the tree says: read only, unchecked, unpredicted, for an address, centered, hidden,
    /// and its caret and selection where they were put; GTK's own where the tree says nothing.
    func testAFieldTakesWordsAsTheTreeSays() {
        onUIThread {
            let host = GTKRuntime.running {
                VStack {
                    TextField("abcdefg")
                        .isReadOnly(true)
                        .isSpellCheckEnabled(false)
                        .isTextPredictionEnabled(false)
                        .inputPurpose(.email)
                        .textAlignment(horizontal: .center)
                        .isPassword(true)
                        .selection(TextSelection(start: 2, count: 3))
                    TextField("")
                }
            }
            let fields = host.views(GTKTextFieldView.self)

            XCTAssertEqual(fields[0].facts, [
                "read only", "hints \(GTK_INPUT_HINT_NO_SPELLCHECK.rawValue)",
                "purpose \(GTK_INPUT_PURPOSE_EMAIL.rawValue)", "alignment 0.5", "hidden", "selected 2-5",
            ])
            XCTAssertEqual(fields[1].facts, [
                "editable", "hints 0", "purpose \(GTK_INPUT_PURPOSE_FREE_FORM.rawValue)", "alignment 0.0", "shown",
                "selected 0-0",
            ])
        }
    }

    /// Typed words take their font and color, and the placeholder its own color in full, where GTK dims it.
    func testTypedWordsTakeTheirFontAndColor() {
        onUIThread {
            let host = GTKRuntime.running {
                VStack {
                    TextField("").placeholder("MMM").placeholderColor(Color(hex: 0xFF0000)).font(.size(40).weight(.bold)).width(200)
                    TextField("MMM").textColor(Color(hex: 0x0000FF)).font(.size(40).weight(.bold)).width(200)
                    TextField("MMM").width(200)
                }
                .alignment(horizontal: .start, vertical: .top)
            }
            let fields = host.views(GTKTextFieldView.self)
            host.settle { fields[0].shows(0xFFFF_0000) }

            XCTAssertTrue(fields[0].shows(0xFFFF_0000), "the placeholder red, not dimmed")
            XCTAssertTrue(fields[1].shows(0xFF00_00FF), "the words blue")
            XCTAssertGreaterThan(fields[1].frame.height, fields[2].frame.height + 10, "at 40 pixels")
        }
    }

    /// Typed words stand in the platform's family of letters one width, and in the desktop's own font where that
    /// is said - a field takes its family through its words' class.
    func testTypedWordsStandInThePlatformsOwnFamilies() {
        onUIThread {
            let host = GTKRuntime.running {
                VStack {
                    TextField("iiii").font(.monospaced).width(200)
                    TextField("iiii").font(.system).width(200)
                    TextField("iiii").width(200)
                }
                .alignment(horizontal: .start, vertical: .top)
            }
            let fields = host.views(GTKTextFieldView.self)
            let family = { (field: GTKTextFieldView) -> String? in
                pango_context_get_font_description(gtk_widget_get_pango_context(field.widget))
                    .flatMap { pango_font_description_get_family($0) }.map { String(cString: $0) }
            }
            host.settle { family(fields[0]) == "monospace" }

            XCTAssertEqual(family(fields[0]), "monospace", "letters of one width")
            XCTAssertNotNil(family(fields[2]))
            XCTAssertEqual(family(fields[1]), family(fields[2]), "the desktop's own font said is the font of none said")
            XCTAssertNotEqual(family(fields[1]), "monospace")
        }
    }

    /// An editor's placeholder shows only while it holds no words.
    func testAnEditorsPlaceholderShowsOnlyWhileItHoldsNoWords() throws {
        try onUIThread {
            let host = GTKRuntime.running { VStack { TextEditor("").placeholder("Notes") } }
            let editor = try XCTUnwrap(host.views(GTKTextEditorView.self).first)
            XCTAssertTrue(editor.showsPlaceholder)

            editor.type("one")
            host.runtime.pump.turn()

            XCTAssertFalse(editor.showsPlaceholder)
        }
    }

    /// An editor given a ground of its own stands in it with no box of the theme's - no fill, corners or ring; one
    /// given none keeps an entry's.
    func testAnEditorGivenItsOwnGroundStandsWithNoBox() {
        onUIThread {
            let host = GTKRuntime.running {
                VStack {
                    TextEditor(State(wrappedValue: "").projectedValue)
                    TextEditor(State(wrappedValue: "").projectedValue).background(Color.transparent)
                }
            }
            let editors = host.views(GTKTextEditorView.self)
            XCTAssertTrue(GTKTestHost.classes(of: editors[0].widget).contains(GTKStyleSheet.editor), "an entry's box")
            XCTAssertFalse(GTKTestHost.classes(of: editors[1].widget).contains(GTKStyleSheet.editor), "no box")
            XCTAssertTrue(GTKTestHost.classes(of: editors[1].widget).contains(GTKStyleSheet.bareEditor))
        }
    }

    /// An editor growing with its words takes their height from one line - no scrollbar's length holding it taller,
    /// as it shows none; one that does not keeps a line's - no less than its scrollbar's length - however many it
    /// holds.
    func testAnEditorGrowsWithItsWordsOnlyWhereItIsToldTo() throws {
        try onUIThread {
            let words = State(wrappedValue: "one")
            let host = GTKRuntime.running {
                VStack {
                    TextEditor(words.projectedValue).growsWithText(true).width(200)
                    TextEditor(words.projectedValue).width(200)
                    Button("More") { words.wrappedValue = "one\ntwo\nthree\nfour\nfive" }
                }
                .alignment(horizontal: .start, vertical: .top)
            }
            let editors = host.views(GTKTextEditorView.self)
            let before = editors.map(\.frame.height)
            XCTAssertEqual(before[0], Double(editors[0].lineHeight), accuracy: 1, "one line, held taller by nothing")
            XCTAssertLessThanOrEqual(before[0], before[1], "the other no shorter than a line")

            try XCTUnwrap(host.views(GTKButtonView.self).first).click()
            host.settle { editors[0].frame.height > before[0] + 40 }

            XCTAssertGreaterThan(editors[0].frame.height, before[0] + 40, "grown with its words")
            XCTAssertEqual(editors[1].frame.height, before[1], "a line's height, however many it holds")
        }
    }


    /// An outline nought wide is none at all, the theme's border neither; a field nothing outlines keeps the theme's.
    func testAnOutlineNoughtWideTakesTheThemesBorderAway() {
        onUIThread {
            let words = State(wrappedValue: "")
            let host = GTKRuntime.running {
                VStack {
                    TextField(words.projectedValue)
                    TextField(words.projectedValue).lineWidth(0)
                }
            }
            let fields = host.views(GTKTextFieldView.self)
            XCTAssertEqual(fields.count, 2)
            XCTAssertEqual(gtk_widget_has_css_class(fields[0].widget, "stateui-box-w0"), 0, "the theme's own")
            XCTAssertNotEqual(gtk_widget_has_css_class(fields[1].widget, "stateui-box-w0"), 0, "no border")
        }
    }
}

private extension GTKTextFieldView {
    /// What GTK holds of the field: whether it takes words, the input method's hints and purpose, the words'
    /// alignment, whether they show, and the selection.
    var facts: [String] {
        let words = UnsafeMutablePointer<GtkText>(gtk_editable_get_delegate(widget.opaque))
        var start: Int32 = 0
        var end: Int32 = 0
        _ = gtk_editable_get_selection_bounds(widget.opaque, &start, &end)
        return [
            gtk_editable_get_editable(widget.opaque) != 0 ? "editable" : "read only",
            "hints \(gtk_text_get_input_hints(words).rawValue)",
            "purpose \(gtk_text_get_input_purpose(words).rawValue)",
            "alignment \(gtk_editable_get_alignment(widget.opaque))",
            gtk_text_get_visibility(words) != 0 ? "shown" : "hidden",
            "selected \(start)-\(end)",
        ]
    }
}

private extension GTKView {
    /// Whether GTK draws the color `argb` anywhere on the widget, looked for every two pixels.
    func shows(_ argb: UInt32) -> Bool {
        let size = frame
        let points = stride(from: 0.0, to: size.width, by: 2).flatMap { x in
            stride(from: 0.0, to: size.height, by: 2).map { y in (x, y) }
        }
        return pixels(at: points).contains(argb)
    }
}

private extension GTKTextEditorView {
    /// Changes the editor's words as the user's typing does: written outside a program's write.
    func type(_ words: String) {
        let editor = gtk_scrolled_window_get_child(widget.opaque)!
        gtk_text_buffer_set_text(gtk_text_view_get_buffer(editor.of()), words, -1)
    }

    /// Whether the editor's placeholder shows.
    var showsPlaceholder: Bool {
        GTKTestHost.descendants(of: widget).contains { label in
            GTKTestHost.classes(of: label).contains(GTKTextEditorView.placeholderClass)
                && gtk_widget_get_visible(label) != 0
        }
    }
}
