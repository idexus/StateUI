// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWeb
import XCTest

@MainActor
final class WebSplitViewTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
    }

    func testACellOnlyThresholdKeepsTheFocusedFieldInItsOwnGrid() throws {
        let width = State(wrappedValue: 239.0)
        let text = State(wrappedValue: "Ada")
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                Grid {
                    TextField(text.projectedValue)
                        .gridColumn(byWidth: Thresholds(0).from(220, 1))
                        .gridRow(byWidth: Thresholds(1).from(220, 0))
                        .id("editor")
                }
                .columns(.fill, .fill).rows(.fill, .fill)
                .padding(10).width(width.projectedValue).height(110)
                .layoutDirection(.rightToLeft)
            }
        }
        let field = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("editor"))?.native as? WebElement)
        let node = try XCTUnwrap(field.view?.node)
        try WebBrowser.run("e.focus()", on: node)
        for (size, column, row) in [(239.0, 1, 2), (240, 2, 1), (250, 2, 1), (239, 1, 2)] {
            width.wrappedValue = size
            let cell = "getComputedStyle(e).gridColumnStart === '\(column)' && getComputedStyle(e).gridRowStart === '\(row)'"
            host.settle { (try? WebBrowser.truth(cell, on: node)) == true }
            XCTAssertTrue(try WebBrowser.truth(cell, on: node))
            XCTAssertTrue(try WebBrowser.truth("document.activeElement === e && e.value === 'Ada'", on: node))
        }
        host.finish()
    }

    func testAScopedWebViewKeepsItsDocumentAndFocusedFieldAcrossSplitPanes() throws {
        let left = State(wrappedValue: true)
        let contents = { VStack { WebView(html: "<input id='name' value='original'>").id("web-editor") }.id("opening") }
        let host = WebRuntime.running(reducesMotion: true) {
            SplitView(.horizontal) {
                SplitView(.vertical) { if left.wrappedValue { contents() } }
                SplitView(.vertical) { if !left.wrappedValue { contents() } }
            }
            .identityScope(keeping: ["opening"])
        }
        let initial = try XCTUnwrap(host.views(WebIFrameView.self).first)
        let ready = "!!e.querySelector('iframe').contentDocument?.querySelector('#name')"
        host.settle { (try? WebBrowser.truth(ready, on: initial.node)) == true }
        XCTAssertTrue(try WebBrowser.truth(ready, on: initial.node))
        try WebBrowser.run("""
            const frame = e.querySelector('iframe'), doc = frame.contentDocument, field = doc.querySelector('#name');
            e.originalEditor = { frame, doc, field, loads: 0 };
            frame.addEventListener('load', () => e.originalEditor.loads++);
            field.value = 'unsaved text';
            field.focus();
            field.setSelectionRange(2, 6);
            """, on: initial.node)
        for side in [false, true] {
            left.wrappedValue = side
            host.step()
            host.step()
            let moved = try XCTUnwrap(host.views(WebIFrameView.self).first)
            XCTAssertIdentical(moved, initial)
            XCTAssertTrue(try WebBrowser.truth("""
                (() => {
                    const { frame, doc, field, loads } = e.originalEditor;
                    return frame === e.querySelector('iframe') && frame.contentDocument === doc && loads === 0
                        && document.activeElement === frame && doc.activeElement === field
                        && field.value === 'unsaved text' && field.selectionStart === 2 && field.selectionEnd === 6;
                })()
                """, on: moved.node), "the same loaded document, its unsaved text, selection and keyboard focus")
        }
    }

    func testSplitAndDividerHaveDOMRealizations() {
        let made = WebRegistrations.registry.realization.elements
        XCTAssertTrue(made.contains("SplitView"))
        XCTAssertTrue(made.contains("SplitDivider"))
    }

    func testASeparatorReportsItsNativeRangeAndMovesWithTheKeyboard() throws {
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                SplitView(.horizontal) {
                    Rectangle().minimumWidth(40)
                    Rectangle().minimumWidth(60)
                }
                .dividerThickness(8).width(208).height(100)
            }
        }
        let handle = try XCTUnwrap(host.views(WebSplitDivider.self).first)
        let value = "Number(e.getAttribute('aria-valuenow'))"
        host.settle { (try? WebBrowser.number(value, on: handle.node)) == 100 }
        XCTAssertEqual(try WebBrowser.evaluate("e.getAttribute('role')", on: handle.node), "separator")
        XCTAssertTrue(try WebBrowser.truth("document.getElementById(e.getAttribute('aria-controls')) === e.previousElementSibling", on: handle.node))
        XCTAssertEqual(try WebBrowser.evaluate("e.getAttribute('aria-orientation')", on: handle.node), "vertical")
        XCTAssertEqual(try WebBrowser.number("Number(e.getAttribute('aria-valuemin'))", on: handle.node), 40)
        XCTAssertEqual(try WebBrowser.number("Number(e.getAttribute('aria-valuemax'))", on: handle.node), 140)
        XCTAssertEqual(try WebBrowser.number("e.offsetWidth", on: handle.node), 20)
        XCTAssertEqual(try WebBrowser.number("e.firstElementChild.offsetWidth", on: handle.node), 1)
        try WebBrowser.run("e.focus(); e.dispatchEvent(new KeyboardEvent('keydown', { key: 'ArrowRight', code: 'ArrowRight', bubbles: true }))", on: handle.node)
        host.settle { (try? WebBrowser.number(value, on: handle.node)) == 108 }
        XCTAssertEqual(try WebBrowser.number(value, on: handle.node), 108)
        XCTAssertEqual(try WebBrowser.number("e.previousElementSibling.offsetWidth", on: handle.node), 108)
    }

    func testFixedPaneKeepsOverflowReachableAndTheDecorationTakesNoInput() throws {
        var frame: [Double] = []
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                SplitView(.horizontal) {
                    Rectangle().minimumWidth(120).splitLength(.fixed(60))
                        .hearsLayoutFrame { frame = $0 }
                    Rectangle()
                }
                .dividerThickness(6)
                .divider { _ in Capsule().width(3).height(16) }
                .width(206).height(100)
            }
        }
        let handle = try XCTUnwrap(host.views(WebSplitDivider.self).first)
        let pane = "e.previousElementSibling"
        host.settle { (try? WebBrowser.number(pane + ".offsetWidth", on: handle.node)) == 60 }
        XCTAssertEqual(try WebBrowser.number(pane + ".scrollWidth", on: handle.node), 120)
        XCTAssertEqual(try WebBrowser.number("e.nextElementSibling.offsetLeft", on: handle.node), 66)
        XCTAssertEqual(try WebBrowser.evaluate("e.getAttribute('aria-disabled')", on: handle.node), "true")
        XCTAssertTrue(try WebBrowser.truth("e.querySelector('[inert]')?.getAttribute('aria-hidden') === 'true'", on: handle.node))
        XCTAssertEqual(try WebBrowser.number("e.querySelector('[inert]').offsetWidth", on: handle.node), 6)
        try WebBrowser.run(pane + ".scrollLeft = 45", on: handle.node)
        XCTAssertEqual(try WebBrowser.number(pane + ".scrollLeft", on: handle.node), 45)
        host.settle { frame.first == -45 }
        XCTAssertEqual(frame.first, -45)
    }

    /// An editor in a panel stands in the panel's frame, however short the user makes it: its own look's least - an
    /// editor's lines - gives way, as a platform's editor in a pane does, and nothing of it stands past the split.
    func testAnEditorInAShortPanelStandsWithinTheSplit() throws {
        let draft = State(wrappedValue: "let value = 1")
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                SplitView(.vertical) {
                    Text("let value = 1")
                    TextEditor(draft.projectedValue).splitLength(.fixed(30))
                }
                .width(300).height(100)
            }
        }
        let past = """
            (() => {
              const editor = document.querySelector('textarea'), split = document.querySelector('[role=separator]').parentElement;
              return editor.getBoundingClientRect().bottom - split.getBoundingClientRect().bottom;
            })()
            """
        host.settle { (try? WebBrowser.number(past, on: 0)) != nil }

        XCTAssertLessThanOrEqual(try XCTUnwrap(WebBrowser.number(past, on: 0)), 0.5, "the editor within the split")
    }

    func testAutomaticPaneMeasuresTheWidthStatedByItsChild() throws {
        let stated = State(wrappedValue: 90.0)
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                SplitView(.horizontal) {
                    Rectangle().width(stated.projectedValue).splitLength(.automatic)
                    Rectangle()
                }
                .dividerThickness(4).width(240).height(60)
            }
        }
        let handle = try XCTUnwrap(host.views(WebSplitDivider.self).first)
        let width = "Number(e.getAttribute('aria-valuenow'))"
        host.settle { (try? WebBrowser.number(width, on: handle.node)) == 90 }
        XCTAssertEqual(try WebBrowser.number(width, on: handle.node), 90)
        stated.wrappedValue = 130
        host.settle { (try? WebBrowser.number(width, on: handle.node)) == 130 }
        XCTAssertEqual(try WebBrowser.number(width, on: handle.node), 130)
    }

    func testRightToLeftOverflowOpensAtTheFirstPaneAndBothEndsAreReachable() throws {
        let minimum = State(wrappedValue: 140.0)
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                SplitView(.horizontal) {
                    Rectangle().minimumWidth(minimum.projectedValue)
                    Rectangle().minimumWidth(120)
                }
                .layoutDirection(.rightToLeft).dividerThickness(8).width(200).height(80)
            }
        }
        let split = try XCTUnwrap(host.views(WebSplitView.self).first)
        XCTAssertEqual(try WebBrowser.evaluate("getComputedStyle(e).direction", on: split.node), "rtl")
        host.settle { (try? WebBrowser.number("e.scrollWidth", on: split.viewport.node)) == 268 }
        XCTAssertEqual(try WebBrowser.number("e.scrollLeft", on: split.viewport.node), 68)
        try WebBrowser.run("e.scrollLeft = 0", on: split.viewport.node)
        XCTAssertEqual(try WebBrowser.number("e.scrollLeft", on: split.viewport.node), 0)
        try WebBrowser.run("e.scrollLeft = e.scrollWidth", on: split.viewport.node)
        XCTAssertEqual(try WebBrowser.number("e.scrollLeft", on: split.viewport.node), 68)
        minimum.wrappedValue = 120
        host.settle { (try? WebBrowser.number("e.scrollWidth", on: split.viewport.node)) == 248 }
        XCTAssertEqual(try WebBrowser.number("e.scrollLeft", on: split.viewport.node), 48)
    }

    func testAlignmentMovesASmallChildThroughItsSlotOnTheDisplayClock() throws {
        let clock = DriverClock()
        let atEnd = State(wrappedValue: false)
        let host = WebRuntime.running(clock: clock) {
            VStack {
                SplitView(.horizontal) {
                    Rectangle().width(30).alignment(horizontal: atEnd.wrappedValue ? .end : .start)
                        .accessibilityIdentifier("moving-pane")
                    Rectangle()
                }
                .dividerThickness(8).width(208).height(100)
            }
        }
        let split = try XCTUnwrap(host.views(WebSplitView.self).first)
        let x = "e.querySelector('[data-identifier=moving-pane]').getBoundingClientRect().left - e.getBoundingClientRect().left"
        host.settle { (try? WebBrowser.number(x, on: split.node)) == 0 }
        atEnd.wrappedValue = true
        host.step()
        clock.now += 40
        host.frame()
        let passing = try XCTUnwrap(WebBrowser.number(x, on: split.node))
        XCTAssertGreaterThan(passing, 0)
        XCTAssertLessThan(passing, 70)
        clock.now += 2_000
        host.frame()
        XCTAssertEqual(try WebBrowser.number(x, on: split.node), 70)
    }

    /// A DOCUMENT IN A KEPT VIEW KEEPS WHAT WAS TYPED IN IT as the view goes to another panel, its lifetime heard or not.
    func testAnAnchoredOpeningKeepsItsUnsavedDocumentAcrossPanes() throws {
        let left = State(wrappedValue: true)

        @ViewBuilder func content(_ editing: Bool) -> some View {
            if editing {
                VStack {
                    WebView(html: "<input id='draft' value='original'>")
                        .id("web-editor")
                }
            } else {
                Text("No document")
            }
        }

        func opening() -> some View {
            content(true).id("opening").onCreated {}
        }

        let host = WebRuntime.running(reducesMotion: true) {
            SplitView(.horizontal) {
                VStack { if left.wrappedValue { opening() } }
                VStack { if !left.wrappedValue { opening() } }
            }
            .identityScope(keeping: ["opening"])
        }
        defer { host.finish() }

        let editor = try XCTUnwrap(host.views(WebIFrameView.self).first)
        let ready = "!!e.querySelector('iframe').contentDocument?.querySelector('#draft')"
        host.settle { (try? WebBrowser.truth(ready, on: editor.node)) == true }
        XCTAssertTrue(try WebBrowser.truth(ready, on: editor.node))

        try WebBrowser.run("""
            const frame = e.querySelector('iframe');
            const doc = frame.contentDocument;
            const field = doc.querySelector('#draft');
            e.originalDraft = { doc, field };
            field.value = 'unsaved text';
            field.focus();
            field.setSelectionRange(2, 6);
            """, on: editor.node)

        for side in [false, true] {
            left.wrappedValue = side
            host.step()
            host.step()
            XCTAssertIdentical(host.views(WebIFrameView.self).first, editor)
            XCTAssertTrue(try WebBrowser.truth("""
                (() => {
                    const frame = e.querySelector('iframe');
                    const { doc, field } = e.originalDraft;
                    return frame.contentDocument === doc
                        && field.value === 'unsaved text'
                        && doc.activeElement === field
                        && field.selectionStart === 2
                        && field.selectionEnd === 6;
                })()
                """, on: editor.node),
                "moving the anchored opening discarded the edited document")
        }
    }

    /// A KEPT FIELD TAKES WHAT ITS NEW PANEL GIVES: enabled or not, and the way it is read.
    func testAScopedFieldTakesItsDestinationsEnablementAndDirection() throws {
        let left = State(wrappedValue: true)
        let text = State(wrappedValue: "Draft")
        func field() -> some View {
            TextField(text.projectedValue).id("draft")
        }

        let host = WebRuntime.running(reducesMotion: true) {
            HStack {
                VStack { if left.wrappedValue { field() } }
                    .isEnabled(false)
                    .layoutDirection(.rightToLeft)
                VStack { if !left.wrappedValue { field() } }
                    .layoutDirection(.leftToRight)
            }
            .identityScope(keeping: ["draft"])
        }
        defer { host.finish() }
        host.step()
        let input = try XCTUnwrap(host.views(WebTextInputView.self).first)
        XCTAssertTrue(try WebBrowser.truth("e.disabled && e.dir === 'rtl'",
                                           on: input.node))

        for side in [false, true] {
            left.wrappedValue = side
            host.step()
            host.step()
            XCTAssertIdentical(host.views(WebTextInputView.self).first, input)
            XCTAssertEqual(try WebBrowser.truth("e.disabled", on: input.node), side,
                           "the editor kept its previous panel's enablement")
            XCTAssertEqual(try WebBrowser.evaluate("e.dir", on: input.node),
                           side ? "rtl" : "ltr",
                           "the editor kept its previous panel's direction")
        }
    }

    /// AN EDITOR THAT CAME WHERE ITS LOADING STOOD is kept as it moves: unsaved words and all.
    func testAnEditorThatReplacesLoadingCanStillMove() throws {
        let loaded = State(wrappedValue: false)
        let right = State(wrappedValue: false)

        @ViewBuilder func opening() -> some View {
            if loaded.wrappedValue {
                WebView(html: "<input id='draft' value='original'>")
                    .id("document")
            } else {
                Text("Loading").id("document")
            }
        }

        let host = WebRuntime.running(reducesMotion: true) {
            HStack {
                VStack { if !right.wrappedValue { opening() } }
                VStack { if right.wrappedValue { opening() } }
            }
            .identityScope(keeping: ["document"])
        }
        defer { host.finish() }

        loaded.wrappedValue = true
        host.step()
        let editor = try XCTUnwrap(host.views(WebIFrameView.self).first)
        let ready = "!!e.querySelector('iframe').contentDocument?.querySelector('#draft')"
        host.settle { (try? WebBrowser.truth(ready, on: editor.node)) == true }
        XCTAssertTrue(try WebBrowser.truth(ready, on: editor.node))

        try WebBrowser.run("""
            e.draft = e.querySelector('iframe').contentDocument;
            e.draft.querySelector('#draft').value = 'unsaved';
            """, on: editor.node)

        right.wrappedValue = true
        host.step()
        host.step()

        let moved = try XCTUnwrap(host.views(WebIFrameView.self).first)
        XCTAssertIdentical(moved, editor,
                           "the replacement was never registered with its scope")
        XCTAssertTrue(try WebBrowser.truth("""
            !!e.draft && e.querySelector('iframe').contentDocument === e.draft
                && e.draft.querySelector('#draft').value === 'unsaved'
            """, on: moved.node), "the loaded document was discarded")
    }

    /// A DOCUMENT GOES ON as its panel takes another place in the split, the keyboard elsewhere.
    func testReorderingPanesKeepsAnUnfocusedEditedDocument() throws {
        let first = State(wrappedValue: false)
        func document() -> some View {
            WebView(html: "<input id='draft' value='original'>")
                .id("document")
        }

        let host = WebRuntime.running(reducesMotion: true) {
            SplitView(.horizontal) {
                if first.wrappedValue { document() }
                Text("Files").id("files")
                if !first.wrappedValue { document() }
            }
            .identityScope(keeping: ["document"])
        }
        defer { host.finish() }

        let editor = try XCTUnwrap(host.views(WebIFrameView.self).first)
        let ready = "!!e.querySelector('iframe').contentDocument?.querySelector('#draft')"
        host.settle { (try? WebBrowser.truth(ready, on: editor.node)) == true }
        XCTAssertTrue(try WebBrowser.truth(ready, on: editor.node))

        try WebBrowser.run("""
            const frame = e.querySelector('iframe');
            e.original = frame.contentDocument;
            e.original.querySelector('#draft').value = 'unsaved';
            document.activeElement?.blur();
            """, on: editor.node)
        XCTAssertFalse(try WebBrowser.truth(
            "e.contains(document.activeElement)", on: editor.node))

        first.wrappedValue = true
        host.step()
        host.step()

        XCTAssertIdentical(host.views(WebIFrameView.self).first, editor)
        XCTAssertTrue(try WebBrowser.truth("""
            e.closest('[id^="stateui-split-pane-"]').previousElementSibling === null
            """, on: editor.node), "the document did not move to the first pane")
        XCTAssertTrue(try WebBrowser.truth("""
            e.querySelector('iframe').contentDocument === e.original
              && e.original.querySelector('#draft').value === 'unsaved'
            """, on: editor.node), "reordering the panes discarded the draft")
    }

    /// A PANEL SHUT TO NOTHING KEEPS NO KEYBOARD and takes none, and takes it again once it is open.
    func testAShutPaneCannotKeepOrTakeTheKeyboard() throws {
        let sizes = State(wrappedValue: SplitViewLayout())
        let draft = State(wrappedValue: "Original")
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                SplitView(.horizontal, layout: sizes.projectedValue) {
                    TextField(draft.projectedValue).id("files")
                    Text("Preview").id("preview")
                }
                .dividerThickness(8).width(408).height(100)
            }
        }
        defer { host.finish() }

        let field = try XCTUnwrap(host.views(WebTextInputView.self).first)
        let divider = try XCTUnwrap(host.views(WebSplitDivider.self).first)
        let width = "Number(e.getAttribute('aria-valuenow'))"
        host.settle {
            (try? WebBrowser.number(width, on: divider.node)) == 200
        }
        try WebBrowser.run("e.focus()", on: field.node)
        XCTAssertTrue(try WebBrowser.truth(
            "document.activeElement === e", on: field.node))

        var closed = SplitViewLayout()
        closed[panel: .text("files"), along: .horizontal] =
            SplitPanelAdjustment(declared: .fill, value: .proportional(0))
        sizes.wrappedValue = closed
        host.settle {
            (try? WebBrowser.number(width, on: divider.node)) == 0
        }
        host.step()
        XCTAssertEqual(try WebBrowser.number(width, on: divider.node), 0)

        try WebBrowser.run("e.blur(); e.focus()", on: field.node)
        XCTAssertFalse(try WebBrowser.truth(
            "document.activeElement === e", on: field.node),
            "the closed panel still takes the keyboard")

        sizes.wrappedValue = SplitViewLayout()
        host.settle {
            (try? WebBrowser.number(width, on: divider.node)) == 200
        }
        try WebBrowser.run("e.focus()", on: field.node)
        XCTAssertTrue(try WebBrowser.truth(
            "document.activeElement === e", on: field.node))
    }

    /// A FIELD IN A PANEL KEEPS THE KEYBOARD through a moment its split has no room, as a field anywhere does.
    func testAFieldInAPaneKeepsTheKeyboardThroughAMomentWithoutRoom() throws {
        let (room, draft) = (State(wrappedValue: 100.0), State(wrappedValue: "Original"))
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                SplitView(.horizontal) {
                    TextField(draft.projectedValue).id("files")
                    Text("Preview").id("preview")
                }
                .dividerThickness(8).width(408).height(room.wrappedValue)
            }
        }
        defer { host.finish() }
        let field = try XCTUnwrap(host.views(WebTextInputView.self).first)
        let split = try XCTUnwrap(host.views(WebSplitView.self).first)
        func stands(_ height: Double) {
            host.settle { (try? WebBrowser.number("e.offsetHeight", on: split.node)) == height }
            for _ in 0..<3 { host.step() }
        }
        stands(100)
        try WebBrowser.run("e.focus()", on: field.node)
        for height in [0.0, 100] {
            room.wrappedValue = height
            stands(height)
        }
        XCTAssertTrue(try WebBrowser.truth("document.activeElement === e", on: field.node), "it lost the keyboard for good")
    }

    /// AN EDITOR GOING FROM A PANEL INTO A STACK STANDS IN THE STACK, and in the panel again as it comes back.
    func testAScopedEditorLeavesItsSplitPositionBehind() throws {
        let narrow = State(wrappedValue: false)
        let words = State(wrappedValue: "Draft")

        func editor() -> some View {
            TextField(words.projectedValue)
                .height(36)
                .margin(horizontal: 8, vertical: 0)
                .id("draft")
        }

        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                if narrow.wrappedValue {
                    VStack {
                        Text("Document").height(44)
                        editor()
                        Text("Status").height(24)
                    }
                    .spacing(0).width(300).height(104)
                } else {
                    SplitView(.horizontal) {
                        editor()
                        Text("Preview")
                    }
                    .width(408).height(104)
                }
            }
            .identityScope(keeping: ["draft"])
        }
        defer { host.finish() }

        let field = try XCTUnwrap(host.views(WebTextInputView.self).first)
        let inPane = "!!e.closest('[id^=\"stateui-split-pane-\"]')"
        host.settle { (try? WebBrowser.truth(inPane, on: field.node)) == true }
        XCTAssertTrue(try WebBrowser.truth(inPane, on: field.node))

        narrow.wrappedValue = true
        host.settle { (try? WebBrowser.truth(inPane, on: field.node)) == false }
        for _ in 0..<3 { host.step() }

        XCTAssertIdentical(host.views(WebTextInputView.self).first, field)
        XCTAssertTrue(try WebBrowser.truth("""
            getComputedStyle(e).position !== 'absolute'
            && e.previousElementSibling !== null
            && e.getBoundingClientRect().top >=
               e.previousElementSibling.getBoundingClientRect().bottom - 0.5
            """, on: field.node),
            "the split's editor still stands outside the stack's flow")

        narrow.wrappedValue = false
        host.settle { (try? WebBrowser.truth(inPane, on: field.node)) == true }
        XCTAssertIdentical(host.views(WebTextInputView.self).first, field)
        XCTAssertTrue(try WebBrowser.truth("""
            !e.style.marginInlineStart && !e.style.marginInlineEnd
            """, on: field.node), "the panel counted the margin twice")
    }

    /// WHAT A PANEL DOES NOT SHOW OF ITS VIEW IS NO TARGET.
    func testAFrameSetClipsTheDocumentToItsPanel() throws {
        var frames: FrameSet<String>?
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                SplitView(.horizontal) {
                    Rectangle().minimumWidth(120)
                        .splitLength(.fixed(60)).frameKey("wide")
                    Rectangle()
                }
                .layoutDirection(.leftToRight)
                .dividerThickness(6).width(206).height(100)
                .onFramesChanged(for: String.self) { frames = $0 }
            }
        }
        defer { host.finish() }

        host.settle { frames?["wide"]?.width == 120 }
        let first = try XCTUnwrap(frames)
        XCTAssertEqual(first["wide"]?.width, 120)
        XCTAssertEqual(first.visible("wide")?.width, 60,
                       "the document's invisible half is a target")
        XCTAssertFalse(first.contains(Point(x: 90, y: 30), in: "wide"),
                       "a drop in the other panel reached this one")
    }

    /// A VIEW LEAVING ITS AREA OF A ZSTACK STANDS IN ITS NEW LAYOUT'S FLOW.
    func testAScopedEditorLeavesItsAreaBehind() throws {
        let narrow = State(wrappedValue: false)
        let words = State(wrappedValue: "Draft")
        func editor() -> some View {
            TextField(words.projectedValue).height(36).id("draft")
        }
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                if narrow.wrappedValue {
                    VStack {
                        Text("Document").height(44)
                        editor()
                    }
                    .spacing(0).width(300).height(104)
                } else {
                    ZStack {
                        editor().area(.absolute(Rect(x: 40, y: 10, width: 200, height: 36)))
                    }
                    .width(300).height(104)
                }
            }
            .identityScope(keeping: ["draft"])
        }
        defer { host.finish() }
        let field = try XCTUnwrap(host.views(WebTextInputView.self).first)
        host.settle { (try? WebBrowser.truth("getComputedStyle(e).position === 'absolute'", on: field.node)) == true }

        narrow.wrappedValue = true
        host.settle { (try? WebBrowser.truth("!!e.previousElementSibling", on: field.node)) == true }
        for _ in 0..<3 { host.step() }

        XCTAssertIdentical(host.views(WebTextInputView.self).first, field)
        XCTAssertTrue(try WebBrowser.truth("""
            getComputedStyle(e).position !== 'absolute'
            && e.previousElementSibling !== null
            && e.getBoundingClientRect().top >=
               e.previousElementSibling.getBoundingClientRect().bottom - 0.5
            """, on: field.node), "the editor still stands in its area, over the heading")
    }


    /// A VIEW GOING FROM A LAYOUT'S RUN INTO A PANEL STANDS WHERE THE PANEL PLACES IT, as the author drew it.
    func testAScopedEditorLeavesItsRunBehindInAPanel() throws {
        let wide = State(wrappedValue: false)
        let words = State(wrappedValue: "Draft")
        func editor() -> some View {
            TextField(words.projectedValue).height(36).id("draft")
        }
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                if wide.wrappedValue {
                    SplitView(.horizontal) {
                        editor()
                        Text("Preview")
                    }
                    .width(408).height(104)
                } else {
                    Layout([0]) { _ in
                        editor()
                    } placements: { _ in
                        [Placement(Rect(x: 60, y: 30, width: 200, height: 36), opacity: 0.5)]
                    }
                    .width(408).height(104)
                }
            }
            .identityScope(keeping: ["draft"])
        }
        defer { host.finish() }
        let field = try XCTUnwrap(host.views(WebTextInputView.self).first)
        // The run moves the layout's own holder, never the view kept in it.
        let moved = "e.parentElement.style.transform !== ''"
        host.settle { (try? WebBrowser.truth(moved, on: field.node)) == true }
        XCTAssertTrue(try WebBrowser.truth(moved, on: field.node), "the run has placed the editor's holder")
        XCTAssertNil(field.placedByRun)

        wide.wrappedValue = true
        host.settle { (try? WebBrowser.truth("!!e.closest('[id^=\"stateui-split-pane-\"]')", on: field.node)) == true }
        for _ in 0..<3 { host.step() }

        XCTAssertIdentical(host.views(WebTextInputView.self).first, field)
        XCTAssertTrue(try WebBrowser.truth(
            "getComputedStyle(e).transform === 'none' && getComputedStyle(e).opacity === '1'", on: field.node),
            "the panel's editor is still drawn by the run it left")
    }

    /// A FIELD COMING BACK TO A GRID STANDS IN ITS OWN CELL, whatever cell it stood in meanwhile.
    func testAFieldReturningFromLayersKeepsItsGridColumn() throws {
        let compact = State(wrappedValue: false)
        let words = State(wrappedValue: "Draft")

        func editor() -> some View {
            TextField(words.projectedValue).height(36).id("draft")
        }

        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                if compact.wrappedValue {
                    ZStack { editor() }
                        .width(360).height(60)
                } else {
                    Grid {
                        Button("Files") {}.gridColumn(0)
                        editor().gridColumn(1)
                    }
                    .columns(.fixed(120), .fill)
                    .width(360).height(60)
                }
            }
            .layoutDirection(.leftToRight)
            .identityScope(keeping: ["draft"])
        }
        defer { host.finish() }

        let field = try XCTUnwrap(host.views(WebTextInputView.self).first)
        let second = "getComputedStyle(e).gridColumnStart === '2'"
        let first = "getComputedStyle(e).gridColumnStart === '1'"

        host.settle { (try? WebBrowser.truth(second, on: field.node)) == true }
        XCTAssertTrue(try WebBrowser.truth(second, on: field.node))

        compact.wrappedValue = true
        host.settle { (try? WebBrowser.truth(first, on: field.node)) == true }
        XCTAssertTrue(try WebBrowser.truth(first, on: field.node))

        compact.wrappedValue = false
        host.settle {
            (try? WebBrowser.truth("!!e.previousElementSibling",
                                   on: field.node)) == true
        }
        for _ in 0..<3 { host.step() }

        XCTAssertIdentical(host.views(WebTextInputView.self).first, field)
        XCTAssertTrue(try WebBrowser.truth(second, on: field.node),
                      "the ZStack's grid area survived the return to column two")
        XCTAssertTrue(try WebBrowser.truth("""
            e.getBoundingClientRect().left >=
              e.previousElementSibling.getBoundingClientRect().right - 0.5
            """, on: field.node), "the editor covers Files")
    }

    /// WHAT A FITTING PANEL SHOWS PAST ITS VIEW'S EDGE is a target there.
    func testAFrameSetLeavesAFittingPaneUnclipped() throws {
        var frames: FrameSet<String>?
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                SplitView(.horizontal) {
                    ZStack {
                        Rectangle().fill(.red)
                            .area(.absolute(Rect(
                                x: 50, y: 10, width: 40, height: 30)))
                            .frameKey("badge")
                    }
                    .width(60)
                    .alignment(horizontal: .start)
                    .splitLength(.fixed(100))
                    Rectangle()
                }
                .layoutDirection(.leftToRight)
                .dividerThickness(6).width(206).height(100)
                .onFramesChanged(for: String.self) { frames = $0 }
            }
        }
        defer { host.finish() }

        host.settle { frames?["badge"] != nil }
        let snapshot = try XCTUnwrap(frames)
        XCTAssertEqual(try XCTUnwrap(snapshot["badge"]).width, 40,
                       accuracy: 0.5)
        XCTAssertEqual(try XCTUnwrap(snapshot.visible("badge")).width, 40,
                       accuracy: 0.5, "a fitting pane clipped the badge")
        XCTAssertTrue(snapshot.contains(Point(x: 75, y: 20), in: "badge"))
    }

    /// A FIELD GOING FROM AN AREA INTO A PANEL STANDS WHERE THE PANEL PLACES IT, no edge of the area on it.
    func testADockedFieldLeavesItsFormerAreasFarEdgesBehind() throws {
        let docked = State(wrappedValue: false)
        let words = State(wrappedValue: "Draft")

        func editor() -> some View {
            TextField(words.projectedValue)
                .width(100).height(36)
                .alignment(horizontal: .end, vertical: .bottom)
                .id("draft")
        }

        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                if docked.wrappedValue {
                    SplitView(.horizontal) {
                        editor().splitLength(.fixed(100))
                        Text("Preview")
                    }
                    .dividerThickness(6).width(306).height(100)
                } else {
                    ZStack {
                        editor().area(.absolute(Rect(
                            x: 120, y: 24, width: 100, height: 36)))
                    }
                    .width(306).height(100)
                }
            }
            .layoutDirection(.leftToRight)
            .identityScope(keeping: ["draft"])
        }
        defer { host.finish() }

        let field = try XCTUnwrap(host.views(WebTextInputView.self).first)
        host.settle {
            (try? WebBrowser.truth(
                "!!e.style.right && !!e.style.bottom",
                on: field.node)) == true
        }
        XCTAssertTrue(try WebBrowser.truth(
            "!!e.style.right && !!e.style.bottom", on: field.node))

        docked.wrappedValue = true
        host.settle {
            (try? WebBrowser.truth(
                "!!e.closest('[id^=\"stateui-split-pane-\"]')",
                on: field.node)) == true
        }
        for _ in 0..<3 { host.step() }

        XCTAssertIdentical(host.views(WebTextInputView.self).first, field)
        XCTAssertTrue(try WebBrowser.truth("""
            !e.style.right && !e.style.bottom
            && !e.style.justifySelf && !e.style.alignSelf
            """, on: field.node), "the panel kept the area's insets")

        XCTAssertTrue(try WebBrowser.truth("""
            (() => {
                const field = e.getBoundingClientRect();
                const doc = e.parentElement.getBoundingClientRect();
                return Math.abs(field.left - doc.left) < 0.5
                    && Math.abs(field.top - doc.top) < 0.5;
            })()
            """, on: field.node), "the field stands outside its document")
    }

    /// A FIELD GOING INTO A GRID SETS OUT FROM WHERE IT STOOD.
    func testAScopedGridMoveStartsWhereTheFieldStood() throws {
        let clock = DriverClock()
        let moved = State(wrappedValue: false)
        let words = State(wrappedValue: "Draft")

        func editor() -> some View {
            TextField(words.projectedValue)
                .width(80).height(36)
                .alignment(horizontal: .start, vertical: .top)
                .id("draft")
        }

        let host = WebRuntime.running(clock: clock) {
            ZStack {
                VStack {
                    if !moved.wrappedValue { editor() }
                }
                .width(320).height(60)

                Grid {
                    if moved.wrappedValue { editor().gridColumn(1) }
                }
                .columns(.fixed(120), .fill)
                .width(320).height(60)
                .motionLaw(.eased(.milliseconds(200), curve: .linear))
            }
            .width(320).height(60)
            .alignment(horizontal: .start, vertical: .top)
            .layoutDirection(.leftToRight)
            .identityScope(keeping: ["draft"])
        }
        defer { host.finish() }

        let field = try XCTUnwrap(host.views(WebTextInputView.self).first)
        func left() throws -> Double {
            try XCTUnwrap(WebBrowser.number(
                "e.getBoundingClientRect().left", on: field.node))
        }

        host.settle { field.slot != nil }
        let before = try left()

        moved.wrappedValue = true
        host.step()
        let start = try left()
        clock.now += 100
        host.frame()
        let halfway = try left()
        clock.now += 200
        host.frame()
        let end = try left()

        XCTAssertIdentical(host.views(WebTextInputView.self).first, field)
        XCTAssertEqual(end - before, 120, accuracy: 1)
        XCTAssertEqual(start, before, accuracy: 1,
                       "the move started in the former layout's coordinates")
        XCTAssertEqual(halfway, (before + end) / 2, accuracy: 2)
    }
}
