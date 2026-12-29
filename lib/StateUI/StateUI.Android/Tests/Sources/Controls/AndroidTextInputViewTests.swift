// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAndroid
import StateUIConformance
import XCTest

/// A greeting over a field, as HelloWorld's page has it.
@MainActor
func greeting(name: State<String>, submitted: Received<Int> = Received(), maximumLength: Int = 40) -> some View {
    VStack {
        Text(name.wrappedValue.isEmpty ? "Hello!" : "Hello, \(name.wrappedValue)!")
        TextField(name.projectedValue)
            .placeholder("Type your name")
            .maximumLength(maximumLength)
            .onSubmitted { submitted.values.append(1) }
    }
}

final class AndroidTextInputViewTests: XCTestCase {
    static var allTests: [(String, (AndroidTextInputViewTests) -> () throws -> Void)] {
        [
            ("testEachKeystrokeReachesTheStateAndStaysTyped", testEachKeystrokeReachesTheStateAndStaysTyped),
            ("testAnOutlineNoughtWideTakesTheThemesFrameAway", testAnOutlineNoughtWideTakesTheThemesFrameAway),
            ("testAnEditorPlacedTallerKeepsNoScrollItsWordsDoNotLeave", testAnEditorPlacedTallerKeepsNoScrollItsWordsDoNotLeave),
            ("testAnEditorThatDoesNotGrowShowsEveryLineItsRoomHolds", testAnEditorThatDoesNotGrowShowsEveryLineItsRoomHolds),
            ("testAnEditInTheMiddleKeepsTheUsersCaret", testAnEditInTheMiddleKeepsTheUsersCaret),
            ("testTypingStopsAtTheMaximumLength", testTypingStopsAtTheMaximumLength),
            ("testWordsStillComposedAreCutOnceCommitted", testWordsStillComposedAreCutOnceCommitted),
            ("testACompositionUnderWaySurvivesTheEditorsMove", testACompositionUnderWaySurvivesTheEditorsMove),
            ("testAnEditorMovedToAnotherPanelKeepsItsFocus", testAnEditorMovedToAnotherPanelKeepsItsFocus),
            ("testAnEditorSqueezedToNothingForAMomentTakesBackItsFocus", testAnEditorSqueezedToNothingForAMomentTakesBackItsFocus),
            ("testAnEditorSqueezedAndKeptAsideTakesBackItsFocus", testAnEditorSqueezedAndKeptAsideTakesBackItsFocus),
            ("testAnEditorSetAsideGivesUpItsFocus", testAnEditorSetAsideGivesUpItsFocus),
            ("testAnEditorInAScrollerSqueezedTakesBackItsFocus", testAnEditorInAScrollerSqueezedTakesBackItsFocus),
            ("testAnEditorTakesBackTheFocusAndroidHandedOn", testAnEditorTakesBackTheFocusAndroidHandedOn),
            ("testFocusingABarSearchReachesItsExpandedField", testFocusingABarSearchReachesItsExpandedField),
            ("testTypingAndSubmittingOpenTheBarSearch", testTypingAndSubmittingOpenTheBarSearch),
            ("testAnEditorTakesBackTheFocusFromAViewThatLeft", testAnEditorTakesBackTheFocusFromAViewThatLeft),
            ("testTheUsersChoiceWhileAnEditorHasNoRoomStands", testTheUsersChoiceWhileAnEditorHasNoRoomStands),
            ("testTheProgramsChoiceWhileAnEditorHasNoRoomStands", testTheProgramsChoiceWhileAnEditorHasNoRoomStands),
            ("testAnEditorThatLeavesWhileSqueezedClaimsNothing", testAnEditorThatLeavesWhileSqueezedClaimsNothing),
            ("testAStateWriteShowsTheWordsAndIsNotHeardAsTyping", testAStateWriteShowsTheWordsAndIsNotHeardAsTyping),
            ("testAPasswordHidesTheWordsAndKeepsThem", testAPasswordHidesTheWordsAndKeepsThem),
            ("testAPasswordReadOnlyAndBackKeepsItsWeight", testAPasswordReadOnlyAndBackKeepsItsWeight),
            ("testReturnSubmitsOnce", testReturnSubmitsOnce),
            ("testAReturnsReleaseStaysOnTheFieldItsSubmitAimedAt", testAReturnsReleaseStaysOnTheFieldItsSubmitAimedAt),
            ("testAHardwareReturnStartsANewLineInAnEditor", testAHardwareReturnStartsANewLineInAnEditor),
            ("testAReturnKeyIsCaptionedAsTheTreeSays", testAReturnKeyIsCaptionedAsTheTreeSays),
            ("testAReturnThatEndsTheTypingTakesTheKeyboardDown", testAReturnThatEndsTheTypingTakesTheKeyboardDown),
            ("testASearchFieldSubmitsItsSearch", testASearchFieldSubmitsItsSearch),
            ("testAnEditorTakesSeveralLinesAndGrowsOnlyWhenTold", testAnEditorTakesSeveralLinesAndGrowsOnlyWhenTold),
            ("testWordsStandAcrossAsTheTreeSaysAndDownAsTheKindDoes", testWordsStandAcrossAsTheTreeSaysAndDownAsTheKindDoes),
            ("testAPurposeGivesTheKeyboardItsKeysAndItsCapitals", testAPurposeGivesTheKeyboardItsKeysAndItsCapitals),
        ]
    }

    func testEachKeystrokeReachesTheStateAndStaysTyped() throws {
        try onMainActor {
            let name = State(wrappedValue: "")
            let host = AndroidRuntime.running { greeting(name: name) }
            let field = try XCTUnwrap(host.views(AndroidTextInputView.self).first)

            for letter in ["A", "d", "a"] {
                field.type(letter)
            }

            XCTAssertEqual(name.wrappedValue, "Ada")
            XCTAssertEqual(field.text, "Ada")
            XCTAssertEqual(field.caret, 3)
            XCTAssertEqual(host.views(AndroidTextView.self).map(\.text), ["Hello, Ada!"])
        }
    }

    /// The render a keystroke causes carries the same words back: the field is not written, and the caret stays.
    func testAnEditInTheMiddleKeepsTheUsersCaret() throws {
        try onMainActor {
            let name = State(wrappedValue: "")
            let host = AndroidRuntime.running { greeting(name: name) }
            let field = try XCTUnwrap(host.views(AndroidTextInputView.self).first)
            field.type("Aa")

            field.select(from: 1, length: 0)
            field.type("d")

            XCTAssertEqual(name.wrappedValue, "Ada")
            XCTAssertEqual(field.caret, 2)
        }
    }

    func testTypingStopsAtTheMaximumLength() throws {
        try onMainActor {
            let name = State(wrappedValue: "")
            let host = AndroidRuntime.running { greeting(name: name, maximumLength: 3) }
            let field = try XCTUnwrap(host.views(AndroidTextInputView.self).first)

            field.type("Ada")
            field.type("m")

            XCTAssertEqual(name.wrappedValue, "Ada")
            XCTAssertEqual(field.text, "Ada")
        }
    }

    /// Words an input method still composes stand as typed past the field's bound - cut, the composition would be
    /// lost - and are cut once it commits them.
    func testWordsStillComposedAreCutOnceCommitted() throws {
        try onMainActor {
            let name = State(wrappedValue: "")
            let host = AndroidRuntime.running { greeting(name: name, maximumLength: 4) }
            let field = try XCTUnwrap(host.views(AndroidTextInputView.self).first)

            Java.frame {
                let info = Java.new(AndroidDriver.editorInfo, AndroidDriver.newEditorInfo)
                guard let connection = Java.callObject(
                    field.reference, AndroidDriver.onCreateInputConnection, .object(info.reference))
                else { return XCTFail("the field gives no input connection") }
                _ = Java.callBool(connection, Self.setComposingText, .object(Java.string("zhongguo")), .int(1))
                XCTAssertEqual(field.text, "zhongguo", "standing as composed")

                _ = Java.callBool(connection, AndroidDriver.commitText, .object(Java.string("zhongguo")), .int(1))
                XCTAssertEqual(field.text, "zhon", "cut once committed")
            }
            XCTAssertEqual(name.wrappedValue, "zhon")
        }
    }

    @MainActor static let setComposingText = Java.method(
        AndroidDriver.inputConnection, "setComposingText", "(Ljava/lang/CharSequence;I)Z")
    @MainActor static let setSelection = Java.method(AndroidDriver.inputConnection, "setSelection", "(II)Z")
    @MainActor static let finishComposingText = Java.method(AndroidDriver.inputConnection, "finishComposingText", "()Z")

    /// An editor moved to a panel of another split - its whole column of ancestors new, as a rotation turns one
    /// arrangement into another - keeps the focus it had: the same native editor, still focused.
    func testAnEditorMovedToAnotherPanelKeepsItsFocus() throws {
        try onMainActor {
            let left = State(wrappedValue: true)
            let text = State(wrappedValue: "AB")
            let driver = AndroidDriver()
            _ = driver.start(clock: nil, reducesMotion: true) {
                VStack {
                    Button("First") {}
                    if left.wrappedValue {
                        SplitView(.horizontal) {
                            VStack { TextEditor(text.projectedValue).id("draft") }
                            VStack { Text("Beside") }
                        }
                    } else {
                        SplitView(.vertical) {
                            VStack { Text("Above") }
                            VStack { TextEditor(text.projectedValue).id("draft") }
                        }
                    }
                }
                .identityScope(keeping: ["draft"])
            }
            defer { driver.close() }
            let host = try XCTUnwrap(driver.runtime)
            let editor = try XCTUnwrap(host.views(AndroidTextInputView.self).first)
            XCTAssertTrue(Java.callBool(editor.reference, TestJava.requestFocus))
            for side in [false, true] {
                left.wrappedValue = side
                for _ in 0..<10 { driver.step() }
                XCTAssertIdentical(host.views(AndroidTextInputView.self).first, editor, "the same editor")
                XCTAssertTrue(
                    Java.callBool(editor.reference, TestJava.hasFocus),
                    "moved \(side ? "back" : "across"), the focus on \(TestWindow.focused)")
            }
        }
    }

    /// An editor its layout gives no room for a moment - as a rotation squeezes it - takes back the keyboard once it
    /// has room again, its selection as it was: Android handed the focus on as the room went, which nobody chose, and
    /// the application hears nothing of it.
    func testAnEditorSqueezedToNothingForAMomentTakesBackItsFocus() throws {
        try onMainActor {
            let height = State(wrappedValue: 80.0)
            let text = State(wrappedValue: "ABCD")
            let range = State(wrappedValue: TextSelection(start: 1, count: 2))
            let focused = State(wrappedValue: false)
            let within = Received<Bool>()
            let driver = AndroidDriver()
            _ = driver.start(clock: nil, reducesMotion: true) {
                VStack {
                    Button("First") {}
                    TextEditor(text.projectedValue).selection(range.projectedValue)
                        .isFocused(into: focused.projectedValue).height(height.wrappedValue)
                }
                .onFocusWithinChanged { within.values.append($0) }
            }
            defer { driver.close() }
            let host = try XCTUnwrap(driver.runtime)
            let editor = try XCTUnwrap(host.views(AndroidTextInputView.self).first)
            XCTAssertTrue(Java.callBool(editor.reference, TestJava.requestFocus))
            for _ in 0..<10 { driver.step() }
            XCTAssertTrue(focused.wrappedValue)
            within.values.removeAll()
            for room in [0.0, 80.0] {
                height.wrappedValue = room
                for _ in 0..<10 { driver.step() }
            }
            XCTAssertTrue(Java.callBool(editor.reference, TestJava.hasFocus), "the focus on \(TestWindow.focused)")
            XCTAssertEqual(range.wrappedValue, TextSelection(start: 1, count: 2), "its selection as it was")
            XCTAssertTrue(focused.wrappedValue, "never heard to lose it")
            XCTAssertEqual(within.values, [], "the focus never heard to leave the stack")
        }
    }

    /// An editor squeezed to no room, then kept out of the tree for a moment by its identity scope - as a rotation
    /// swaps a narrow workspace for a wide one - takes back the keyboard once it stands with room again.
    func testAnEditorSqueezedAndKeptAsideTakesBackItsFocus() throws {
        try onMainActor {
            let shows = State(wrappedValue: true)
            let height = State(wrappedValue: 80.0)
            let driver = AndroidDriver()
            _ = driver.start(clock: nil, reducesMotion: true) {
                VStack {
                    Button("First") {}
                    if shows.wrappedValue { VStack { TextEditor("AB").height(height.wrappedValue).id("draft") } }
                }
                .identityScope(keeping: ["draft"])
            }
            defer { driver.close() }
            let host = try XCTUnwrap(driver.runtime)
            let editor = try XCTUnwrap(host.views(AndroidTextInputView.self).first)
            XCTAssertTrue(Java.callBool(editor.reference, TestJava.requestFocus))
            height.wrappedValue = 0
            for _ in 0..<10 { driver.step() }
            shows.wrappedValue = false
            for _ in 0..<10 { driver.step() }
            shows.wrappedValue = true
            height.wrappedValue = 80
            for _ in 0..<10 { driver.step() }
            XCTAssertIdentical(host.views(AndroidTextInputView.self).first, editor, "the same editor")
            XCTAssertTrue(Java.callBool(editor.reference, TestJava.hasFocus), "the focus on \(TestWindow.focused)")
        }
    }

    /// An editor in a scroller, squeezed and given room again by the scroller's own layout, takes back the keyboard.
    func testAnEditorInAScrollerSqueezedTakesBackItsFocus() throws {
        try onMainActor {
            let height = State(wrappedValue: 80.0)
            let driver = AndroidDriver()
            _ = driver.start(clock: nil, reducesMotion: true) {
                VStack {
                    Button("First") {}
                    ScrollView { VStack { TextEditor("AB").height(height.wrappedValue) } }.height(200)
                }
            }
            defer { driver.close() }
            let host = try XCTUnwrap(driver.runtime)
            let editor = try XCTUnwrap(host.views(AndroidTextInputView.self).first)
            XCTAssertTrue(Java.callBool(editor.reference, TestJava.requestFocus))
            for room in [0.0, 80.0] {
                height.wrappedValue = room
                for _ in 0..<10 { driver.step() }
            }
            XCTAssertTrue(Java.callBool(editor.reference, TestJava.hasFocus), "the focus on \(TestWindow.focused)")
        }
    }

    /// A view that becomes able to take the keyboard while the editor has no room - Android hands it the focus - gives
    /// it back once the editor has room again.
    func testAnEditorTakesBackTheFocusAndroidHandedOn() throws {
        try onMainActor {
            let height = State(wrappedValue: 80.0)
            let later = State(wrappedValue: false)
            let driver = AndroidDriver()
            _ = driver.start(clock: nil, reducesMotion: true) {
                VStack {
                    Button("Later") {}.isEnabled(later.wrappedValue)
                    TextEditor("AB").height(height.wrappedValue)
                }
            }
            defer {
                driver.close()
                TestWindow.touchMode(true)
            }
            let host = try XCTUnwrap(driver.runtime)
            let editor = try XCTUnwrap(host.views(AndroidTextInputView.self).first)
            XCTAssertTrue(Java.callBool(editor.reference, TestJava.requestFocus))
            // Off the touch screen's mode, as a keyboard leaves it: there Android hands a free focus on.
            TestWindow.touchMode(false)
            height.wrappedValue = 0
            for _ in 0..<10 { driver.step() }
            later.wrappedValue = true
            for _ in 0..<10 { driver.step() }
            XCTAssertTrue(TestWindow.focused.contains("Button"), "Android handed the focus on: \(TestWindow.focused)")
            height.wrappedValue = 80
            for _ in 0..<10 { driver.step() }
            XCTAssertTrue(Java.callBool(editor.reference, TestJava.hasFocus), "the focus on \(TestWindow.focused)")
        }
    }

    /// A view Android handed the focus to while the editor had no room, taken away meanwhile, moves the focus by
    /// Android's hand again: the editor takes it back once it has room.
    func testAnEditorTakesBackTheFocusFromAViewThatLeft() throws {
        try onMainActor {
            let height = State(wrappedValue: 80.0)
            let later = State(wrappedValue: false)
            let shows = State(wrappedValue: true)
            let driver = AndroidDriver()
            _ = driver.start(clock: nil, reducesMotion: true) {
                VStack {
                    if shows.wrappedValue { Button("Later") {}.isEnabled(later.wrappedValue) }
                    TextEditor("AB").height(height.wrappedValue)
                }
            }
            defer {
                driver.close()
                TestWindow.touchMode(true)
            }
            let host = try XCTUnwrap(driver.runtime)
            let editor = try XCTUnwrap(host.views(AndroidTextInputView.self).first)
            XCTAssertTrue(Java.callBool(editor.reference, TestJava.requestFocus))
            // Off the touch screen's mode, as a keyboard leaves it: there Android hands a free focus on.
            TestWindow.touchMode(false)
            height.wrappedValue = 0
            for _ in 0..<10 { driver.step() }
            later.wrappedValue = true
            for _ in 0..<10 { driver.step() }
            XCTAssertTrue(TestWindow.focused.contains("Button"), "Android handed the focus on: \(TestWindow.focused)")
            shows.wrappedValue = false
            for _ in 0..<10 { driver.step() }
            height.wrappedValue = 80
            for _ in 0..<10 { driver.step() }
            XCTAssertTrue(Java.callBool(editor.reference, TestJava.hasFocus), "the focus on \(TestWindow.focused)")
        }
    }

    /// A field the user takes while the editor has no room keeps the keyboard once the editor has room again, and the
    /// application hears the editor lose it.
    func testTheUsersChoiceWhileAnEditorHasNoRoomStands() throws {
        try onMainActor {
            let height = State(wrappedValue: 80.0)
            let focused = State(wrappedValue: false)
            let driver = AndroidDriver()
            _ = driver.start(clock: nil, reducesMotion: true) {
                VStack {
                    TextField("Other").id("other")
                    TextEditor("AB").isFocused(into: focused.projectedValue).height(height.wrappedValue)
                }
            }
            defer { driver.close() }
            let host = try XCTUnwrap(driver.runtime)
            let views = host.views(AndroidTextInputView.self)
            let (field, editor) = (try XCTUnwrap(views.first), try XCTUnwrap(views.last))
            XCTAssertTrue(Java.callBool(editor.reference, TestJava.requestFocus))
            height.wrappedValue = 0
            for _ in 0..<10 { driver.step() }
            XCTAssertTrue(Java.callBool(field.reference, TestJava.requestFocus), "the user takes the field")
            for _ in 0..<10 { driver.step() }
            height.wrappedValue = 80
            for _ in 0..<10 { driver.step() }
            XCTAssertTrue(Java.callBool(field.reference, TestJava.hasFocus), "the focus on \(TestWindow.focused)")
            XCTAssertFalse(focused.wrappedValue, "the editor heard to lose it")
        }
    }

    /// A view the program focuses while the editor has no room keeps the keyboard once the editor has room again.
    func testTheProgramsChoiceWhileAnEditorHasNoRoomStands() throws {
        try onMainActor {
            let height = State(wrappedValue: 80.0)
            let driver = AndroidDriver()
            _ = driver.start(clock: nil, reducesMotion: true) {
                VStack {
                    TextField("Other").id("other")
                    TextEditor("AB").height(height.wrappedValue)
                }
            }
            defer { driver.close() }
            let host = try XCTUnwrap(driver.runtime)
            let views = host.views(AndroidTextInputView.self)
            let (field, editor) = (try XCTUnwrap(views.first), try XCTUnwrap(views.last))
            XCTAssertTrue(Java.callBool(editor.reference, TestJava.requestFocus))
            height.wrappedValue = 0
            for _ in 0..<10 { driver.step() }
            host.focus(try XCTUnwrap(host.runtime.tree.root?.first(id: .named("other"))))
            for _ in 0..<10 { driver.step() }
            height.wrappedValue = 80
            for _ in 0..<10 { driver.step() }
            XCTAssertTrue(Java.callBool(field.reference, TestJava.hasFocus), "the focus on \(TestWindow.focused)")
        }
    }

    /// An editor that leaves while it has no room claims nothing: a field the user takes afterward keeps the keyboard.
    func testAnEditorThatLeavesWhileSqueezedClaimsNothing() throws {
        try onMainActor {
            let height = State(wrappedValue: 80.0)
            let shows = State(wrappedValue: true)
            let driver = AndroidDriver()
            _ = driver.start(clock: nil, reducesMotion: true) {
                VStack {
                    TextField("Other").id("other")
                    if shows.wrappedValue { TextEditor("AB").height(height.wrappedValue) }
                }
            }
            defer { driver.close() }
            let host = try XCTUnwrap(driver.runtime)
            let views = host.views(AndroidTextInputView.self)
            let (field, editor) = (try XCTUnwrap(views.first), try XCTUnwrap(views.last))
            XCTAssertTrue(Java.callBool(editor.reference, TestJava.requestFocus))
            height.wrappedValue = 0
            for _ in 0..<10 { driver.step() }
            shows.wrappedValue = false
            for _ in 0..<10 { driver.step() }
            XCTAssertTrue(Java.callBool(field.reference, TestJava.requestFocus))
            height.wrappedValue = 80
            for _ in 0..<10 { driver.step() }
            XCTAssertTrue(Java.callBool(field.reference, TestJava.hasFocus), "the focus on \(TestWindow.focused)")
        }
    }

    /// An input method's composition stays open through its report, the state's patch and the editor's move between
    /// panels: the same editor, the same words, no selection told while they stay marked - the state bound to it keeps
    /// the caret it had - and once committed the composed words stand once and the caret after them is told once.
    /// Committed as they stand, no words change and the caret is told all the same.
    func testACompositionUnderWaySurvivesTheEditorsMove() throws {
        for commit in ["漢", ""] { try composeMoveAndCommit(commit) }
    }

    private func composeMoveAndCommit(_ commit: String) throws {
        try onMainActor {
            let left = State(wrappedValue: true)
            let text = State(wrappedValue: "AB")
            let range = State(wrappedValue: TextSelection())
            var texts: [String] = []
            var selections: [TextSelection] = []
            @MainActor @ViewBuilder func editor() -> some View {
                TextEditor(text.projectedValue).selection(range.projectedValue).id("draft")
                    .onTextChanged { texts.append($0) }.onSelectionChanged { selections.append($0) }
            }
            let host = AndroidRuntime.running {
                SplitView(.horizontal) {
                    VStack { if left.wrappedValue { editor() } }
                    VStack { if !left.wrappedValue { editor() } }
                }
                .identityScope(keeping: ["draft"])
            }
            let view = try XCTUnwrap(host.views(AndroidTextInputView.self).first)
            let words = commit.isEmpty ? "AかB" : "A\(commit)B"
            Java.frame {
                let info = Java.new(AndroidDriver.editorInfo, AndroidDriver.newEditorInfo)
                guard let connection = Java.callObject(
                    view.reference, AndroidDriver.onCreateInputConnection, .object(info.reference))
                else { return XCTFail("the editor gives no input connection") }
                _ = Java.callBool(connection, Self.setSelection, .int(1), .int(1))
                host.runtime.pump.turn()
                XCTAssertEqual(range.wrappedValue, TextSelection(start: 1))
                texts.removeAll()
                selections.removeAll()
                _ = Java.callBool(connection, Self.setComposingText, .object(Java.string("か")), .int(1))
                host.runtime.pump.turn()
                XCTAssertEqual(text.wrappedValue, "AかB")
                XCTAssertEqual(selections, [], "no caret told inside marked words")
                XCTAssertEqual(range.wrappedValue, TextSelection(start: 1), "the state keeps the caret it had")
                for side in [false, true] {
                    left.wrappedValue = side
                    host.runtime.pump.turn()
                    host.layOut()
                    XCTAssertIdentical(host.views(AndroidTextInputView.self).first, view, "the same editor")
                    XCTAssertEqual(view.text, "AかB", "moved \(side ? "back" : "across")")
                    XCTAssertEqual(selections, [], "moved \(side ? "back" : "across")")
                }
                if commit.isEmpty {
                    _ = Java.callBool(connection, Self.finishComposingText)
                } else {
                    _ = Java.callBool(connection, AndroidDriver.commitText, .object(Java.string(commit)), .int(1))
                }
                host.runtime.pump.turn()
                XCTAssertEqual(view.text, words, "the composition replaced once")
            }
            XCTAssertEqual(text.wrappedValue, words)
            XCTAssertEqual(texts.first, "AかB")
            XCTAssertEqual(texts.last, words)
            XCTAssertEqual(selections, [TextSelection(start: 2)], "committed \(words): the caret after them, once")
            XCTAssertEqual(range.wrappedValue, TextSelection(start: 2))
        }
    }

    func testAStateWriteShowsTheWordsAndIsNotHeardAsTyping() throws {
        try onMainActor {
            let name = State(wrappedValue: "")
            let typed = Received<String>()
            let host = AndroidRuntime.running {
                VStack {
                    TextField(name.projectedValue).onTextChanged { typed.values.append($0) }
                    Button("Ada") { name.wrappedValue = "Ada" }
                }
            }
            let field = try XCTUnwrap(host.views(AndroidTextInputView.self).first)

            try XCTUnwrap(host.views(AndroidButtonView.self).first).click()

            XCTAssertEqual(field.text, "Ada")
            XCTAssertEqual(field.caret, 3)
            XCTAssertEqual(typed.values, [])
        }
    }

    func testAPasswordHidesTheWordsAndKeepsThem() throws {
        try onMainActor {
            let name = State(wrappedValue: "")
            let hidden = State(wrappedValue: false)
            let host = AndroidRuntime.running {
                VStack {
                    TextField(name.projectedValue).isPassword(hidden.wrappedValue).font(.weight(.bold))
                    Button("Hide") { hidden.wrappedValue = true }
                }
            }
            let field = try XCTUnwrap(host.views(AndroidTextInputView.self).first)
            field.type("secret")

            try XCTUnwrap(host.views(AndroidButtonView.self).first).click()

            XCTAssertTrue(field.isPassword)
            XCTAssertEqual(field.text, "secret")
            XCTAssertEqual(
                Java.callStaticInt(AndroidDriver.testText, AndroidDriver.weight, .object(field.reference)), 700,
                "the weight drawn after the words were hidden")
            XCTAssertEqual(name.wrappedValue, "secret")
        }
    }

    /// A password made read only and editable again keeps the weight the tree gives it: Android draws a password's
    /// kind of input in its own face each time the kind is set.
    func testAPasswordReadOnlyAndBackKeepsItsWeight() throws {
        try onMainActor {
            let name = State(wrappedValue: "secret")
            let readOnly = State(wrappedValue: false)
            let host = AndroidRuntime.running {
                VStack {
                    TextField(name.projectedValue).isPassword(true).isReadOnly(readOnly.wrappedValue).font(.weight(.bold))
                    Button("Lock") { readOnly.wrappedValue.toggle() }
                }
            }
            let field = try XCTUnwrap(host.views(AndroidTextInputView.self).first)
            let lock = try XCTUnwrap(host.views(AndroidButtonView.self).first)
            @MainActor func weight() -> Int32 {
                Java.callStaticInt(AndroidDriver.testText, AndroidDriver.weight, .object(field.reference))
            }
            XCTAssertEqual(weight(), 700)

            lock.click()
            XCTAssertEqual(weight(), 700, "the weight drawn once the password is read only")
            lock.click()
            XCTAssertEqual(weight(), 700, "and once it is editable again")
        }
    }

    /// The keyboard's action, and a hardware Return pressed and let go, each submit once.
    func testReturnSubmitsOnce() throws {
        try onMainActor {
            let name = State(wrappedValue: "")
            let submitted = Received<Int>()
            let host = AndroidRuntime.running { greeting(name: name, submitted: submitted) }
            let field = try XCTUnwrap(host.views(AndroidTextInputView.self).first)

            // EditorInfo.IME_ACTION_DONE, and KeyEvent.KEYCODE_ENTER.
            Java.call(field.reference, TestJava.onEditorAction, .int(6))
            field.press(key: 66)

            XCTAssertEqual(submitted.values.count, 2)
        }
    }

    /// A Return is one keystroke: its release does not reach, as a Return of its own, the field its submit put the
    /// focus on - out of touch mode Android takes a Return released on a line for a move to the view below it, and
    /// a scanner's Enter would press the button there.
    func testAReturnsReleaseStaysOnTheFieldItsSubmitAimedAt() throws {
        try onMainActor {
            let path = State(wrappedValue: [Int]())
            let driver = AndroidDriver()
            _ = driver.start(clock: nil, reducesMotion: false) {
                NavigationStack(path.projectedValue) {
                    TextField(State(wrappedValue: "").projectedValue).onSubmitted { path.wrappedValue = [1] }
                } destination: { _ in
                    FieldWithHandlePage()
                }
            }
            defer {
                driver.close()
                TestWindow.touchMode(true)
            }
            let host = try XCTUnwrap(driver.runtime)
            let typed = try XCTUnwrap(host.views(AndroidTextInputView.self).first)
            XCTAssertTrue(Java.callBool(typed.reference, TestJava.requestFocus))
            TestWindow.touchMode(false)

            TestWindow.press(key: 66) {
                for _ in 0..<10 {
                    driver.step()
                }
            }
            for _ in 0..<10 {
                driver.step()
            }

            XCTAssertEqual(path.wrappedValue, [1])
            let field = try XCTUnwrap(host.views(AndroidTextInputView.self).last)
            let below = try XCTUnwrap(host.views(AndroidButtonView.self).first)
            XCTAssertTrue(
                Java.callBool(field.reference, TestJava.hasFocus), "the field the page's handle is on, not \(TestWindow.focused)")
            XCTAssertFalse(Java.callBool(below.reference, TestJava.hasFocus), "the button below it")
        }
    }

    /// A hardware Return in an editor starts a new line, as the keyboard's does.
    /// An editor that scrolled while it stood short - Android scrolls a short box to its caret - and is then placed
    /// tall enough for every line keeps no scroll its words do not leave: its first line shows again.
    func testAnEditorPlacedTallerKeepsNoScrollItsWordsDoNotLeave() throws {
        try onMainActor {
            let draft = State(wrappedValue: "first\nsecond\nthird")
            let host = AndroidRuntime.running { TextEditor(draft.projectedValue) }
            host.layOut()
            let editor = try XCTUnwrap(host.views(AndroidTextInputView.self).first)
            editor.layout(Rect(x: 0, y: 0, width: 200, height: 20))
            Java.call(editor.reference, JavaAPI.scrollTo, .int(0), .int(40))
            XCTAssertEqual(Java.callInt(editor.reference, JavaAPI.getScrollY), 40)

            editor.layout(Rect(x: 0, y: 0, width: 200, height: 600))
            XCTAssertEqual(Java.callInt(editor.reference, JavaAPI.getScrollY), 0, "three lines fit: nothing left to scroll")
        }
    }

    /// An editor that does not grow stands a line tall where nothing gives it room; given a taller room it shows
    /// every line the room holds, holding none back.
    func testAnEditorThatDoesNotGrowShowsEveryLineItsRoomHolds() throws {
        try onMainActor {
            let draft = State(wrappedValue: "first\nsecond\nthird")
            let host = AndroidRuntime.running { TextEditor(draft.projectedValue).height(300) }
            host.layOut()
            let editor = try XCTUnwrap(host.views(AndroidTextInputView.self).first)
            let held = Java.callInt(editor.reference, TestJava.getExtendedPaddingTop)
                + Java.callInt(editor.reference, TestJava.getExtendedPaddingBottom)
            let own = Java.callInt(editor.reference, JavaAPI.getCompoundPaddingTop)
                + Java.callInt(editor.reference, JavaAPI.getCompoundPaddingBottom)
            XCTAssertEqual(held, own, "no room is kept from its lines")
        }
    }

    func testAHardwareReturnStartsANewLineInAnEditor() throws {
        try onMainActor {
            let draft = State(wrappedValue: "")
            let host = AndroidRuntime.running { TextEditor(draft.projectedValue) }
            let editor = try XCTUnwrap(host.views(AndroidTextInputView.self).first)

            editor.type("one")
            editor.press(key: 66)
            editor.type("two")

            XCTAssertEqual(draft.wrappedValue, "one\ntwo")
        }
    }

    /// A field's return key is Done where nothing is said - the platform's own return ends the typing, and the
    /// keyboard goes down - and the tree's choice where it is; a search field's is a search.
    func testAReturnKeyIsCaptionedAsTheTreeSays() {
        onMainActor {
            let host = AndroidRuntime.running {
                VStack {
                    TextField("")
                    TextField("").submitLabel(.next)
                    SearchField("")
                }
            }
            let fields = host.views(AndroidTextInputView.self)

            // EditorInfo.IME_ACTION_DONE, IME_ACTION_NEXT and IME_ACTION_SEARCH.
            XCTAssertEqual(fields.map { Java.callInt($0.reference, TestJava.getImeOptions) }, [6, 5, 3])
        }
    }

    /// A RETURN THAT ENDS THE TYPING TAKES THE KEYBOARD DOWN, the focus with it - Go and Search as Done does, which
    /// Android's own field would leave up; Send keeps both for the next message.
    func testAReturnThatEndsTheTypingTakesTheKeyboardDown() {
        onMainActor {
            let host = AndroidRuntime.running {
                VStack {
                    TextField("").submitLabel(.go)
                    TextField("").submitLabel(.send)
                    SearchField("")
                }
            }
            let fields = host.views(AndroidTextInputView.self)
            XCTAssertEqual(fields.count, 3)

            let keeps = fields.map { field in
                XCTAssertTrue(Java.callBool(field.reference, TestJava.requestFocus), "the field takes the focus")
                field.submitted()
                return Java.callBool(field.reference, TestJava.hasFocus)
            }
            XCTAssertEqual(keeps, [false, true, false], "Send alone keeps the keyboard")
        }
    }

    func testASearchFieldSubmitsItsSearch() throws {
        try onMainActor {
            let query = State(wrappedValue: "")
            let searched = Received<String>()
            let host = AndroidRuntime.running {
                SearchField(query.projectedValue).onSubmitted { searched.values.append(query.wrappedValue) }
            }
            let field = try XCTUnwrap(host.views(AndroidTextInputView.self).first)

            field.type("ada")
            Java.call(field.reference, TestJava.onEditorAction, .int(3))

            XCTAssertEqual(query.wrappedValue, "ada")
            XCTAssertEqual(searched.values, ["ada"])
        }
    }

    /// An editor takes several lines; it grows with them only where the tree says so, and one that does not is
    /// as tall as its room.
    func testAnEditorTakesSeveralLinesAndGrowsOnlyWhenTold() {
        onMainActor {
            let draft = State(wrappedValue: "one\ntwo\nthree")
            let host = AndroidRuntime.running {
                VStack {
                    TextEditor(draft.projectedValue).alignment(horizontal: .start)
                    TextEditor(draft.projectedValue).growsWithText(true).alignment(horizontal: .start)
                    TextEditor(draft.projectedValue).height(100).alignment(horizontal: .start)
                }
            }
            host.layOut()
            let editors = host.views(AndroidTextInputView.self)

            XCTAssertEqual(editors[0].text, "one\ntwo\nthree")
            XCTAssertGreaterThan(editors[1].frame.height, editors[0].frame.height * 3 / 2, "three lines against one")
            XCTAssertEqual(editors[2].frame.height, 200, "its room, at two pixels a point")
            let multiLine = Java.callInt(editors[0].reference, TestJava.getInputType) & 0x20000
            XCTAssertEqual(multiLine, 0x20000)
        }
    }

    /// A field's words and its placeholder stand across it where `horizontalTextAlignment` says, and down where
    /// its kind stands them: a line's in its middle, an editor's at its top.
    func testWordsStandAcrossAsTheTreeSaysAndDownAsTheKindDoes() {
        onMainActor {
            let words = State(wrappedValue: "")
            let host = AndroidRuntime.running {
                VStack {
                    TextField(words.projectedValue).textAlignment(horizontal: .center)
                    SearchField(words.projectedValue).textAlignment(horizontal: .end)
                    TextEditor(words.projectedValue).textAlignment(horizontal: .center)
                }
            }
            let gravity = host.views(AndroidTextInputView.self).map { Java.callInt($0.reference, JavaAPI.getGravity) }

            XCTAssertEqual(gravity, [
                AndroidViewConstants.gravity(across: .center) | AndroidViewConstants.gravity(down: .center),
                AndroidViewConstants.gravity(across: .end) | AndroidViewConstants.gravity(down: .center),
                AndroidViewConstants.gravity(across: .center) | AndroidViewConstants.gravity(down: .top),
            ])
        }
    }

    /// A purpose picks the keys a keyboard offers and where capitals go: plain words are taken as typed, with no
    /// suggestions; an address takes its keys; text starts its sentences in capitals; a password stays hidden and
    /// corrected by nothing.
    func testAPurposeGivesTheKeyboardItsKeysAndItsCapitals() {
        onMainActor {
            let words = State(wrappedValue: "")
            let host = AndroidRuntime.running {
                VStack {
                    TextField(words.projectedValue).inputPurpose(.plain)
                    TextField(words.projectedValue).inputPurpose(.email)
                    TextField(words.projectedValue).inputPurpose(.text)
                    TextField(words.projectedValue).inputPurpose(.numeric)
                    TextField(words.projectedValue).inputPurpose(.email).isPassword(true)
                }
            }
            let types = host.views(AndroidTextInputView.self).map { Java.callInt($0.reference, TestJava.getInputType) }

            // InputType: TEXT 0x1, NUMBER 0x2; EMAIL 0x20, PASSWORD 0x80; CAP_SENTENCES 0x4000, AUTO_CORRECT 0x8000,
            // NO_SUGGESTIONS 0x80000; a number's DECIMAL 0x2000.
            XCTAssertEqual(types.map { String($0, radix: 16) }, ["80001", "8021", "c001", "2002", "81"])
        }
    }

    /// An outline nought wide is none at all: a shape of the host's own, with no outline, stands in place of the
    /// theme's frame; a field nothing outlines keeps the theme's.
    func testAnOutlineNoughtWideTakesTheThemesFrameAway() {
        onMainActor {
            let words = State(wrappedValue: "")
            let host = AndroidRuntime.running {
                VStack {
                    TextField(words.projectedValue)
                    TextField(words.projectedValue).lineWidth(0)
                }
            }
            let fields = host.views(AndroidTextInputView.self)
            XCTAssertEqual(fields.count, 2)
            XCTAssertNil(fields.first?.drawnOutline, "the theme's own")
            XCTAssertEqual(fields.last?.drawnOutline?.width, 0, "a shape with no outline in its place")
        }
    }

    /// A BAR'S SEARCH THE DRIVER FOCUSES IS THE FIELD THE USER SEES: opened from behind its magnifier first.
    func testFocusingABarSearchReachesItsExpandedField() throws {
        try onMainActor {
            let driver = AndroidDriver()
            defer { driver.close() }
            let query = State(wrappedValue: "a")
            let tree = driver.start(clock: nil, reducesMotion: true) {
                VStack {
                    Toolbar {
                        SearchField(query.projectedValue)
                            .collapses(.always).id("search")
                    }.width(320)
                }
            }
            let item = try XCTUnwrap(tree.root?.first(id: .named("search")))
            let field = try XCTUnwrap((item.native as? AndroidElement)?.view)
            try driver.perform(.focus, on: item)
            driver.step()
            XCTAssertTrue(Java.callBool(field.reference, JavaAPI.isAttachedToWindow),
                          "the focused search is still behind its magnifier")
            XCTAssertTrue(try driver.focused(item))
            try driver.perform(.pressKeys(KeyboardShortcut(.escape, modifiers: [])), on: item)
            driver.step()
            XCTAssertFalse(try driver.focused(item))
            XCTAssertFalse(AndroidDriver.isInWindow(field))
            XCTAssertEqual(query.wrappedValue, "")
        }
    }

    /// TYPING IN A BAR'S SEARCH, AND SUBMITTING IT, REACH THE FIELD THE USER SEES: opened from behind its magnifier first.
    func testTypingAndSubmittingOpenTheBarSearch() throws {
        try onMainActor {
            for act in [DriverAction.type("tea"), .submit] {
                let driver = AndroidDriver()
                defer { driver.close() }
                let query = State(wrappedValue: "")
                let tree = driver.start(clock: nil, reducesMotion: true) {
                    VStack {
                        Toolbar {
                            SearchField(query.projectedValue)
                                .collapses(.always)
                                .onSubmitted {}
                                .id("search")
                        }.width(320)
                    }
                }
                let item = try XCTUnwrap(tree.root?.first(id: .named("search")))
                let field = try XCTUnwrap((item.native as? AndroidElement)?.view)
                XCTAssertFalse(AndroidDriver.isInWindow(field))
                try driver.perform(act, on: item)
                driver.step()
                XCTAssertTrue(AndroidDriver.isInWindow(field),
                              "\(act) reached a search behind its magnifier")
            }
        }
    }

    /// An editor its scope sets aside gives up the keyboard: nothing is typed out of sight.
    func testAnEditorSetAsideGivesUpItsFocus() throws {
        try onMainActor {
            let shows = State(wrappedValue: true)
            let driver = AndroidDriver()
            _ = driver.start(clock: nil, reducesMotion: true) {
                VStack {
                    Button("First") {}
                    if shows.wrappedValue { VStack { TextEditor("AB").height(80).id("draft") } }
                }
                .identityScope(keeping: ["draft"])
            }
            defer { driver.close() }
            let editor = try XCTUnwrap(try XCTUnwrap(driver.runtime).views(AndroidTextInputView.self).first)
            XCTAssertTrue(Java.callBool(editor.reference, TestJava.requestFocus))
            shows.wrappedValue = false
            for _ in 0..<10 { driver.step() }
            XCTAssertFalse(Java.callBool(editor.reference, TestJava.hasFocus), "it types on out of sight")
        }
    }
}

/// A page whose field takes the focus each time the page appears, over a button.
private struct FieldWithHandlePage: View {
    @State private var field = Control<TextField>()

    var body: some View {
        let field = self.field
        return VStack {
            TextField(State(wrappedValue: "").projectedValue).control(field)
            Button("Below")
        }
        .onAppearing(policy: .ignoreWhileRunning) { try await field.focus() }
    }
}
