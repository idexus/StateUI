// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `FocusElementContract` on a host: the keyboard put on an element and taken off it, heard both ways; each case
/// made for every element wearing the tier.
@_spi(Host) public enum FocusElementFamily: ConformanceFamily {
    public static let name = "FocusElement"

    public static var cases: [ConformanceCase] {
        Specimens.wearing(FocusElementContract.self).map { $0 == SplitDividerContract.name ? focusesTheDivider : focused($0) }
            + [TextFieldContract.name, SearchFieldContract.name].flatMap { field in
                [hiddenField(field, byItsHolder: true), hiddenField(field, byItsHolder: false)]
            }
            + [TextFieldContract.name, TextEditorContract.name].map(squeezedField)
    }

    /// The keyboard put on the element is heard coming, and heard going as it is taken off. One that refuses it on a
    /// host says so and hears nothing.
    @MainActor
    static func focused(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).theKeyboardComingAndGoingIsHeard", proves: [
            VerdictSubject(FocusElementContract.focus, on: element), VerdictSubject(FocusElementContract.unfocus, on: element),
            VerdictSubject(FocusElementContract.isFocusedChanged, on: element),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)], mayProveAbsence: true) { s in
            let handle = FocusHandle()
            let heard = Received<Bool>()
            let took = Received<Bool>()
            let focus = Button("Focus", policy: .ignoreWhileRunning) { took.values.append(try await handle.focus()) }.id("focus")
            let unfocus = Button("Unfocus", policy: .ignoreWhileRunning) { try await handle.unfocus() }.id("unfocus")
            if element == ToolbarSearchFieldContract.name {
                let field = Control<SearchField>()
                handle.hold(field)
                s.start {
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        VStack { focus; unfocus }
                            .toolbar {
                                SearchField("")
                                    .control(field)
                                    .onEvent(FocusElementContract.isFocusedChanged) { heard.values.append($0) }
                                    .id("specimen")
                            }
                    } destination: { _ in Text("Pushed") }
                }
            } else {
                s.start {
                    VStack {
                        ViewDressing.wearing(Specimens.view(element, [
                            Hear(FocusElementContract.isFocusedChanged) { heard.values.append($0) },
                        ]), handle)
                        focus
                        unfocus
                    }
                }
            }
            let view = try s.element("specimen")

            try s.perform(.activate, on: s.element("focus"))
            s.settle { !took.values.isEmpty && (took.values == [false] || heard.values == [true]) }
            // The act answers, taken or refused: one that never answers is a host's failure, not the toolkit's refusal.
            s.expect(took.values.count, 1, "the focus act answered")
            guard took.values == [true] else {
                guard took.values == [false] else { return }
                s.turn()
                s.expect(heard.values, [], "a view that refused the keyboard hears nothing")
                s.expect(try s.focused(view), false)
                throw s.absent("\(Specimens.element(of: element)) takes no keyboard focus here: it refuses it, and nothing is heard")
            }
            s.expect(heard.values, [true], "the keyboard coming heard")
            s.expect(try s.focused(view), true)

            try s.perform(.activate, on: s.element("unfocus"))
            s.settle { heard.values == [true, false] }
            s.expect(heard.values, [true, false], "and its going")
            s.expect(try s.focused(view), false)
        }
    }

    /// A field holding the keyboard keeps it through a moment its layout gives it no room - as a rotation squeezes it,
    /// to the least a field stands where its toolkit keeps one - and nothing is heard of it: the keyboard's coming
    /// alone.
    /// Design: docs/design/host/runtime.md#the-focus
    @MainActor
    static func squeezedField(_ field: String) -> ConformanceCase {
        ConformanceCase("\(field).keepsTheKeyboardThroughAMomentWithoutRoom", proves: [
            VerdictSubject(FocusElementContract.isFocusedChanged, on: field),
        ], needs: [
            VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
            VerdictSubject(FocusElementContract.focus, on: field),
            VerdictSubject(VisualElementContract.height, on: field),
            VerdictSubject(ViewContract.presentationFrame, on: field),
        ]) { s in
            let handle = FocusHandle()
            let heard = Received<Bool>()
            let took = Received<Bool>()
            let drawn = Received<[Double]>()
            let room = State(wrappedValue: 80.0)
            s.start(reducesMotion: true) {
                VStack {
                    Button("Focus", policy: .ignoreWhileRunning) { took.values.append(try await handle.focus()) }
                        .id("focus")
                    ViewDressing.wearing(Specimens.view(field, [
                        Write(VisualElementContract.height, room.wrappedValue),
                        Hear(FocusElementContract.isFocusedChanged) { heard.values.append($0) },
                        HearFrame(ViewContract.presentationFrame) { drawn.values.append($0) },
                    ]), handle)
                }
            }
            let view = try s.element("specimen")
            try s.perform(.activate, on: s.element("focus"))
            s.settle { !took.values.isEmpty && heard.values == [true] }
            s.expect(took.values, [true], "the field took the keyboard")

            // Laid out with no room, then with its room again: waited for as the host draws it, not by turns.
            room.wrappedValue = 0
            let squeezed = { (drawn.values.last.map(ViewFrameReport.place)?.last ?? 80) < 80 }
            s.settle { squeezed() }
            s.expect(squeezed(), true, "laid out with no room, or the least it stands")
            room.wrappedValue = 80
            s.settle { drawn.values.last.map(ViewFrameReport.place)?.last == 80 && (try? s.focused(view)) == true }
            s.expect(try s.focused(view), true, "the keyboard kept")
            s.expect(heard.values, [true], "nothing heard but its coming")
        }
    }

    /// A field of either kind holding the keyboard gives it up as it stands hidden - the view holding it hidden, or
    /// its own visibility taken away: its going heard, and the field focused no more, on every host.
    /// Design: docs/design/host/runtime.md#the-focus
    @MainActor
    static func hiddenField(_ field: String, byItsHolder: Bool) -> ConformanceCase {
        let name = byItsHolder ? "aFieldWhoseHolderIsHiddenGivesUpTheKeyboard" : "aFieldMadeInvisibleGivesUpTheKeyboard"
        return ConformanceCase("\(field).\(name)", proves: [
            VerdictSubject(FocusElementContract.isFocusedChanged, on: field),
        ], needs: [
            VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
            VerdictSubject(FocusElementContract.focus, on: field),
            VerdictSubject(VisualElementContract.isVisible, on: byItsHolder ? StackContract.name : field),
        ]) { s in
            let handle = FocusHandle()
            let heard = Received<Bool>()
            let took = Received<Bool>()
            let shown = State(wrappedValue: true)
            // Hidden at once, standing in its window - the way a toolkit may leave it the keyboard.
            s.start(reducesMotion: true) {
                VStack {
                    VStack {
                        ViewDressing.wearing(Specimens.view(field, [
                            Hear(FocusElementContract.isFocusedChanged) { heard.values.append($0) },
                        ]), handle)
                        .isVisible(byItsHolder || shown.wrappedValue)
                    }
                    .isVisible(!byItsHolder || shown.wrappedValue)
                    Button("Focus", policy: .ignoreWhileRunning) { took.values.append(try await handle.focus()) }.id("focus")
                }
            }
            let view = try s.element("specimen")
            try s.perform(.activate, on: s.element("focus"))
            s.settle { !took.values.isEmpty && heard.values == [true] }
            s.expect(took.values, [true], "the field took the keyboard")
            s.expect(try s.focused(view), true)

            // Hidden by the program, nothing pressed: a press could move the keyboard by itself.
            shown.wrappedValue = false
            s.settle { heard.values == [true, false] }
            s.expect(heard.values, [true, false], "its going heard as it stands hidden")
            s.expect(try s.focused(view), false, "and focused no more")
        }
    }
}
