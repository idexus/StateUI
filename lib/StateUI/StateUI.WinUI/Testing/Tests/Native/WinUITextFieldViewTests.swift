// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIWinUI
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWinUI
@testable import StateUIWinUIDriver
import XCTest

final class WinUITextFieldViewTests: XCTestCase {
    /// A field turned into a password stands as WinUI's `PasswordBox` in the field's place, holding the words typed,
    /// its placeholder, its name to automation, its focus and its taps heard; turned back, a `TextBox` again, with
    /// no handler left hanging on the box let go.
    func testAPasswordFieldIsAPasswordBoxInTheFieldsPlace() throws {
        try onUIThread {
            let hidden = State(wrappedValue: false)
            let words = State(wrappedValue: "")
            let focused = State(wrappedValue: false)
            let host = WinUIRuntime.running {
                VStack {
                    TextField(words.projectedValue)
                        .isPassword(hidden.wrappedValue)
                        .placeholder("Password")
                        .isFocused(into: focused.projectedValue)
                        .accessibilityIdentifier("secret")
                        .onTapped {}
                        .width(200)
                }
            }
            host.layOut()
            let field = try XCTUnwrap(host.views(WinUITextFieldView.self).first)
            field.type("hunter2")
            host.settle { words.wrappedValue == "hunter2" }
            let hung = stateui_winui_hung_handlers()
            let listening = stateui_winui_listeners()

            hidden.wrappedValue = true
            host.settle { Self.read(field, "password") == "1" }
            XCTAssertEqual(Self.read(field, "password"), "1", "a PasswordBox")
            XCTAssertEqual(field.text, "hunter2", "the words typed kept")
            XCTAssertEqual(Self.read(field, "placeholder"), "Password")
            XCTAssertEqual(field.automationWords.identifier, "secret")
            host.layOut()
            XCTAssertTrue(field.reaches(100, field.frame.height / 2), "standing in the field's place")

            field.type("hunter3")
            host.settle { words.wrappedValue == "hunter3" }
            XCTAssertEqual(words.wrappedValue, "hunter3", "the password's typing heard")
            XCTAssertTrue(stateui_winui_focus(field.handle, true))
            host.settle { focused.wrappedValue }
            XCTAssertTrue(focused.wrappedValue, "its focus heard")

            hidden.wrappedValue = false
            host.settle { Self.read(field, "password") == "0" }
            XCTAssertEqual(Self.read(field, "password"), "0", "a TextBox again")
            XCTAssertEqual(field.text, "hunter3")
            host.settle { stateui_winui_hung_handlers() == hung }
            XCTAssertEqual(stateui_winui_hung_handlers(), hung, "no handler left on a box let go")
            XCTAssertEqual(stateui_winui_listeners(), listening, "one listener, the field's")
        }
    }

    /// A field's paint that follows its size - a capsule's corners - stands on the password box swapped into its
    /// place and follows its size there, its taps heard or not: the paint reads the control the view holds now.
    func testAPasswordFieldsCapsuleFollowsItsSizeOnThePasswordBox() throws {
        for hears in [false, true] {
            try onUIThread {
                let (hidden, tall) = (State(wrappedValue: false), State(wrappedValue: 32.0))
                let words = State(wrappedValue: "")
                let host = WinUIRuntime.running {
                    VStack {
                        if hears {
                            TextField(words.projectedValue).isPassword(hidden.wrappedValue).shape(.capsule)
                                .height(tall.wrappedValue).width(200).onTapped {}
                        } else {
                            TextField(words.projectedValue).isPassword(hidden.wrappedValue).shape(.capsule)
                                .height(tall.wrappedValue).width(200)
                        }
                    }
                }
                host.layOut()
                let field = try XCTUnwrap(host.views(WinUITextFieldView.self).first)
                XCTAssertEqual(Self.read(field, "cornerRadius"), "16,16,16,16", "a capsule \(hears)")

                hidden.wrappedValue = true
                host.settle { Self.read(field, "password") == "1" }
                host.layOut()
                XCTAssertEqual(Self.read(field, "cornerRadius"), "16,16,16,16", "on the password box \(hears)")

                tall.wrappedValue = 48
                host.settle {
                    host.layOut()
                    return Self.read(field, "cornerRadius") == "24,24,24,24"
                }
                XCTAssertEqual(Self.read(field, "cornerRadius"), "24,24,24,24", "following its size there \(hears)")
            }
        }
    }

    /// Words an input method is composing stand whole past the field's bound - cut under it, the composition would be
    /// lost - and are cut once it commits them.
    func testWordsAnInputMethodComposesAreCutOnceCommitted() throws {
        try onUIThread {
            let words = State(wrappedValue: "")
            let host = WinUIRuntime.running { TextField(words.projectedValue).maximumLength(3) }
            let field = try XCTUnwrap(host.views(WinUITextFieldView.self).first)

            WinUICallbacks.table.textChanged(field.number, "かんじか", true)
            host.settle { words.wrappedValue == "かんじか" }
            XCTAssertEqual(words.wrappedValue, "かんじか", "whole while composed")

            WinUICallbacks.table.textChanged(field.number, "漢字か", false)
            WinUICallbacks.table.textChanged(field.number, "漢字かな", false)
            host.settle { words.wrappedValue == "漢字か" }
            XCTAssertEqual(words.wrappedValue, "漢字か", "cut once committed")
        }
    }

    /// A field's drag stands on the box in its place - dragged, taking drops - and the relay lets its offer go
    /// once the field leaves.
    func testAFieldsDragStandsOnTheBoxInItsPlace() throws {
        try onUIThread {
            let hidden = State(wrappedValue: false)
            let shown = State(wrappedValue: true)
            let words = State(wrappedValue: "")
            let offers = stateui_winui_drag_offers()
            let host = WinUIRuntime.running {
                VStack {
                    if shown.wrappedValue {
                        TextField(words.projectedValue).isPassword(hidden.wrappedValue)
                            .dragText("Alpha").onDropped { _ in }
                    }
                }
            }
            let field = try XCTUnwrap(host.views(WinUITextFieldView.self).first)
            XCTAssertEqual(Self.drags(field), [true, true])

            hidden.wrappedValue = true
            host.settle { Self.read(field, "password") == "1" }
            XCTAssertEqual(Self.drags(field), [true, true], "on the PasswordBox in the field's place")

            shown.wrappedValue = false
            host.settle { host.views(WinUITextFieldView.self).isEmpty && stateui_winui_drag_offers() == offers }
            XCTAssertEqual(stateui_winui_drag_offers(), offers, "the offer let go with its field")
        }
    }

    /// A view whose drag goes and comes again hangs its handlers on its element once - a drag, a drop told once -
    /// and takes them off as it leaves.
    func testADragComingAgainHangsItsHandlersOnce() {
        onUIThread {
            let (shown, draggable) = (State(wrappedValue: true), State(wrappedValue: true))
            let hung = stateui_winui_drag_hangs()
            let host = WinUIRuntime.running {
                VStack {
                    if shown.wrappedValue { Text("Words").dragText("Alpha").isDraggable(draggable.wrappedValue) }
                }
            }
            XCTAssertEqual(stateui_winui_drag_hangs() - hung, 1, "the first offer")

            draggable.wrappedValue = false
            host.runtime.pump.turn()
            draggable.wrappedValue = true
            host.runtime.pump.turn()
            XCTAssertEqual(stateui_winui_drag_hangs() - hung, 1, "the offer come again")

            shown.wrappedValue = false
            host.settle { host.views(WinUITextView.self).isEmpty }
            XCTAssertEqual(stateui_winui_drag_hangs() - hung, 0, "taken off as the view left")
        }
    }

    /// Whether `view`'s element can be dragged, and whether it takes drops.
    @MainActor
    private static func drags(_ view: WinUIView) -> [Bool] {
        var canDrag = false
        var allowsDrop = false
        stateui_winui_drag_read(view.handle, &canDrag, &allowsDrop)
        return [canDrag, allowsDrop]
    }

    /// A field takes the traits its purpose gives on every host (`InputTraits`): plain words are neither spell
    /// checked nor predicted, though the tree leaves both on; prose starts its sentences in capitals and a chat
    /// offers emoji, each by its input scope.
    func testAFieldTakesTheTraitsItsPurposeGives() throws {
        try onUIThread {
            let words = State(wrappedValue: "")
            let purpose = State(wrappedValue: InputPurpose.plain)
            let host = WinUIRuntime.running {
                VStack {
                    TextField(words.projectedValue)
                        .inputPurpose(purpose.wrappedValue)
                        .width(200)
                }
            }
            host.layOut()
            let field = try XCTUnwrap(host.views(WinUITextFieldView.self).first)
            XCTAssertEqual(Self.checkedAndPredicted(field), [0, 0], "plain words")

            let scopes: [(InputPurpose, WinUIInputScope)] = [
                (.text, .text), (.chat, .chat), (.email, .email), (.numeric, .number), (.automatic, .default),
            ]
            for (written, scope) in scopes {
                purpose.wrappedValue = written
                host.settle { Self.read(field, "scope") == "\(scope.rawValue)" }
                XCTAssertEqual(Self.read(field, "scope"), "\(scope.rawValue)", "\(written)")
            }
            XCTAssertEqual(Self.checkedAndPredicted(field), [1, 1], "the default's words")
        }
    }

    /// Whether `field`'s words are spell checked and predicted, 1 or 0 each.
    @MainActor private static func checkedAndPredicted(_ field: WinUIView) -> [Int32] {
        var facts = [Int32](repeating: 0, count: 9)
        stateui_winui_field_facts(field.handle, &facts)
        return Array(facts[1...2])
    }

    /// A SEARCH HIDING ITS WORDS IS A PASSWORD BOX, AND THE SEARCH BOX AGAIN: WinUI's search box has no secure form,
    /// so a `PasswordBox` stands in its place holding its words and its placeholder's color, and the search box comes
    /// back holding them - with the color given meanwhile - and no handler left on the box let go.
    func testAHiddenSearchIsAPasswordBoxAndTheSearchBoxAgain() throws {
        try onUIThread {
            let hidden = State(wrappedValue: false)
            let tint = State(wrappedValue: Color.red)
            let host = WinUIRuntime.running {
                VStack {
                    TextField("kot").kind(.search).isPassword(hidden.projectedValue)
                        .placeholder("Search").placeholderColor(tint.wrappedValue).width(200)
                }
            }
            host.layOut()
            let search = try XCTUnwrap(host.views(WinUISearchFieldView.self).first)
            XCTAssertEqual([Self.read(search, "search"), Self.read(search, "password")], ["1", "0"], "a search box")
            XCTAssertTrue(stateui_winui_focus(search.handle, true))
            host.settle { stateui_winui_focused(search.handle) }
            XCTAssertTrue(stateui_winui_focused(search.handle), "the search box holds the keyboard")
            let hung = stateui_winui_hung_handlers()
            let listening = stateui_winui_listeners()

            hidden.wrappedValue = true
            host.settle { Self.read(search, "password") == "1" }
            XCTAssertEqual([Self.read(search, "search"), Self.read(search, "password")], ["0", "1"], "a PasswordBox")
            XCTAssertEqual(search.text, "kot", "its words kept")
            XCTAssertEqual(Self.read(search, "placeholder"), "Search")
            host.settle { stateui_winui_focused(search.handle) }
            XCTAssertTrue(stateui_winui_focused(search.handle), "the keyboard carried to the PasswordBox")

            tint.wrappedValue = .blue
            host.settle { false }
            hidden.wrappedValue = false
            host.settle { Self.read(search, "search") == "1" }
            XCTAssertEqual([Self.read(search, "search"), Self.read(search, "password")], ["1", "0"], "the search box again")
            XCTAssertEqual(search.text, "kot")
            XCTAssertEqual(WinUIDriver.color(Self.read(search, "placeholderForeground"))?.memberValue, Color.blue.memberValue,
                "the color given while it was hidden")
            host.settle { stateui_winui_hung_handlers() == hung }
            XCTAssertEqual(stateui_winui_hung_handlers(), hung, "no handler left on a box let go")
            XCTAssertEqual(stateui_winui_listeners(), listening, "one listener, the search's")
            host.settle { stateui_winui_focused(search.handle) }
            XCTAssertTrue(stateui_winui_focused(search.handle), "and back to the search box")
        }
    }

    /// A FIELD TURNED TO A SEARCH AND BACK IS ITS KIND'S BOX EACH TIME: a text box taking the caret and selection the
    /// tree gives, a search box keeping its own, and a text box taking them again - each made anew, the box let go
    /// leaving no handler behind and hearing nothing more, the user's typing in the box standing heard once.
    func testAFieldTurnedToASearchAndBackTakesItsCaretAgain() throws {
        try onUIThread {
            let kind = State(wrappedValue: TextFieldKind.plain)
            let words = State(wrappedValue: "abcdef")
            let heard = HeardWords()
            let host = WinUIRuntime.running {
                VStack {
                    TextField(words.projectedValue).kind(kind.wrappedValue).cursorPosition(1).selectionLength(2)
                        .onTextChanged { heard.values.append($0) }.id("field").width(200)
                }
            }
            host.layOut()
            @MainActor func selection(_ view: WinUIView) -> [Int32] {
                var facts = [Int32](repeating: 0, count: 9)
                stateui_winui_field_facts(view.handle, &facts)
                return [facts[5], facts[6]]
            }
            let plain = try XCTUnwrap(host.views(WinUITextFieldView.self).first)
            XCTAssertEqual(selection(plain), [1, 2], "a text box takes the caret and the selection")
            let hung = stateui_winui_hung_handlers()

            kind.wrappedValue = .search
            host.settle { !host.views(WinUISearchFieldView.self).isEmpty }
            let search = try XCTUnwrap(host.views(WinUISearchFieldView.self).first)
            XCTAssertEqual(Self.read(search, "search"), "1", "a search box")
            XCTAssertTrue(host.views(WinUITextFieldView.self).isEmpty, "the text box let go")

            kind.wrappedValue = .plain
            host.settle { !host.views(WinUITextFieldView.self).isEmpty }
            let again = try XCTUnwrap(host.views(WinUITextFieldView.self).first)
            XCTAssertFalse(again === plain, "a text box made anew")
            XCTAssertEqual(Self.read(again, "search"), "0")
            XCTAssertEqual(selection(again), [1, 2], "taking the caret and the selection again")
            XCTAssertEqual(again.text, "abcdef")
            host.settle { stateui_winui_hung_handlers() == hung }
            XCTAssertEqual(stateui_winui_hung_handlers(), hung, "no handler left on a box let go")

            again.type("abcdefg")
            host.settle { words.wrappedValue == "abcdefg" }
            XCTAssertEqual(heard.values, ["abcdefg"], "the box standing heard once, and none before it")
        }
    }

    /// A SEARCH HOLDING THE KEYBOARD HIDES AND SHOWS ITS WORDS WITH NOTHING HEARD: the keyboard goes with each box
    /// standing in its place, and the field's focus listener hears no going and no coming again.
    func testASearchsFocusListenerHearsNothingAcrossTheSwap() throws {
        try onUIThread {
            let hidden = State(wrappedValue: false)
            let heard = HeardWords()
            let host = WinUIRuntime.running {
                VStack {
                    TextField("kot").kind(.search).isPassword(hidden.projectedValue).width(200)
                        .onEvent(FocusElementContract.isFocusedChanged) { heard.values.append("focused \($0)") }
                }
            }
            host.layOut()
            let search = try XCTUnwrap(host.views(WinUISearchFieldView.self).first)
            XCTAssertTrue(stateui_winui_focus(search.handle, true))
            host.settle { heard.values == ["focused true"] }
            XCTAssertEqual(heard.values, ["focused true"])

            hidden.wrappedValue = true
            host.settle { Self.read(search, "password") == "1" }
            host.settle { false }
            hidden.wrappedValue = false
            host.settle { Self.read(search, "search") == "1" }
            host.settle { false }
            XCTAssertTrue(stateui_winui_focused(search.handle), "the keyboard carried back")
            XCTAssertEqual(heard.values, ["focused true"], "the swap heard by nobody")
        }
    }

    @MainActor private static func read(_ view: WinUIView, _ what: String) -> String {
        WinUIStrings.read { stateui_winui_read(view.handle, what, $0, $1) }
    }
}

/// The words a field's handler heard, in order.
@MainActor
private final class HeardWords {
    var values: [String] = []
}
