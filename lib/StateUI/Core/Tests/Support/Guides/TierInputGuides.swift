// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI

extension ControlDictionary {
    /// The guides of what the user types into, turns and chooses, and of the keyboard's focus.
    /// Design: docs/design/contracts/dictionary.md#guides
    static let tierInputGuides: [Guide] = [
        (TextInputContract.self, #"""
            ## What every field has

            [TextField](../TextField.md) is one line, [TextEditor](../TextEditor.md) several, [SearchField](../SearchField.md)
            the platform's search field. Each shows a state holding a `String` and writes back what the user types. This page is
            what the three share; what the return key does is [SubmitElement](SubmitElement.md).

            ```swift
            @State var note = ""
            @State var edits = 0

            VStack {
                TextField($note)
                    .placeholder("A note")
                    .maximumLength(80)
                    .onTextChanged { _ in edits += 1 }
                Text("\(note.count) of 80, \(edits) edits")
            }
            .spacing(8)
            ```

            `.onTextChanged` hears the user alone, after the state is written. A write of the application's shows in the field
            and is heard by nobody. `.maximumLength` stops the typing there.

            ## What the text is for

            `.inputPurpose(_:)` picks the keyboard on the screen, the checking, and what the platform offers to fill in:

            | Purpose | For |
            | --- | --- |
            | `.automatic`, unless said | the platform's own keyboard, correction and capitals |
            | `.text` | sentences: a capital at each start, checked and predicted |
            | `.chat` | a conversation: emoji, no correction in the way |
            | `.plain` | a code or a name: no correction, capitals or suggestions |
            | `.email`, `.url` | an address, its signs at hand |
            | `.numeric`, `.telephone` | digits, a phone's keypad |
            | `.username` | the name to sign in with, offered from those the platform keeps |
            | `.newPassword` | a password being made, on a field of `.isPassword(true)`: the platform offers a strong one and keeps it |
            | `.oneTimeCode` | a code received by message |

            ```swift
            @State var name = ""
            @State var password = ""

            VStack {
                TextField($name).placeholder("Name").inputPurpose(.username)
                TextField($password).placeholder("New password").isPassword(true).inputPurpose(.newPassword)
            }
            .spacing(8)
            ```

            A purpose is no check. On most platforms a `.numeric` field still takes letters that are pasted into it, so read the
            text as a number before you trust it: `Int(text)` is nil for anything else.

            `.isSpellCheckEnabled(false)` and `.isTextPredictionEnabled(false)` turn off the marks and the suggested words for
            what is not prose. `.isReadOnly(true)` lets the user select and copy and change nothing, where `.isEnabled(false)`
            takes the field out of use.

            ## The caret and the selection

            A `TextSelection` says where the selection starts and how many characters it holds; none is the caret alone. Both
            count characters as a reader sees them, so one emoji is one. `.selection($range)` carries it both ways:

            ```swift
            struct NotePage: View {
                @State private var draft = "A note"
                @State private var range = TextSelection()

                var body: some View {
                    VStack {
                        TextEditor($draft)
                            .selection($range)
                            .height(120)
                        Text("\(range.count) selected from \(range.start)")
                        Button("Select all") { range = TextSelection(start: 0, count: .max) }
                        Button("Go to the end") { range = TextSelection(start: draft.count) }
                    }
                    .spacing(8)
                }
            }
            ```

            A selection past the end is held to the text, so `count: .max` reaches it. With a plain value,
            `.selection(TextSelection(start: 0, count: .max))` selects once: a name filled in for the user to replace.

            To hear the user alone, with a state or without one, write `.onSelectionChanged`. It is handed the range, after the
            text it belongs to is written:

            ```swift
            @State var draft = "Read the draft twice."
            @State var selected = 0

            VStack {
                TextEditor($draft)
                    .onSelectionChanged { range in selected = range.count }
                    .height(120)
                Text("\(selected) selected")
            }
            ```

            [Show a selection and count user changes](../../authoring/review-desk.md) takes it to a passing test.

            ## Undo

            Undo takes back what the user typed, and the state follows as it follows typing. It never takes back the
            application's words: after a write of yours the field has nothing of the typing before it to undo.

            ## Where platforms differ

            - A Mac has no keyboard on the screen: a purpose sets the checking and what is filled in there.
            - Windows and GNOME fill in no names, passwords or codes.
            - Android turns the spelling marks off with the suggestions, `.isTextPredictionEnabled(false)`, never alone.
            - Windows' search field offers no caret and no selection. A search on a page's bar has neither on any platform: put
              the field in the page where they matter.
            - Safari keeps the steps to undo from before a write of the application's.
            """#),

        (TextFieldElementContract.self, #"""
            ## The button that empties it

            A search field shows one by itself on most platforms, a plain field on few. `.showsClearButton(_:)` says it where
            the platform's field can follow. Where it cannot, put a button beside the field:

            ```swift
            @State var city = "Gdynia"

            HStack {
                TextField($city)
                    .placeholder("City")
                    .width(200)
                Button("Clear") { city = "" }
                    .isEnabled(!city.isEmpty)
            }
            .spacing(8)
            ```

            ## Its width

            A field in a row is at least as wide as twenty digits, and as its placeholder, in its own font. A `.width`, a
            `.fill` column of a [Grid](../Grid.md) or a room given by the layout takes their place.

            ## Where platforms differ

            | Platform | Follows `.showsClearButton` |
            | --- | --- |
            | iPhone, iPad | in both fields |
            | Mac, Web | in a search field; a text field has no such button |
            | Android | in neither: it has no such button |
            | GNOME | in neither: a search field always shows its own, a text field has none |
            | Windows | in neither: a search field always shows its own |
            """#),

        (PlaceholderElementContract.self, #"""
            ## Words while there is nothing

            A placeholder says what belongs there: in a field while it is empty, in a [Picker](../Picker.md) while nothing is
            selected.

            ```swift
            @State var city = ""
            @State var plan: String? = nil

            VStack {
                TextField($city)
                    .placeholder("Gdynia")
                    .accessibilityLabel("City")
                Picker(["Free", "Team"], selection: $plan)
                    .placeholder("Choose a plan")
            }
            .spacing(8)
            ```

            It is no label: it goes as the user types, and with it the only word saying what the field is. Name the field in
            words beside it, or for a screen reader as above. It may come from a state, `.placeholder($hint)`, and in a field it
            takes a color of its own, `.placeholderColor(.gray)`.

            ## Where platforms differ

            - GNOME's picker shows nothing while nothing is selected.
            """#),

        (SubmitElementContract.self, #"""
            ## What Return does

            `.onSubmitted` runs when the user presses Return, or the key in its place on a keyboard on the screen.
            `.submitLabel(_:)` says what that key is called and what the keyboard does next:

            | Label | The keyboard on the screen |
            | --- | --- |
            | `.automatic`, unless said, `.done`, `.go`, `.search` | goes down |
            | `.next` | goes on to the next field |
            | `.send` | stays, for the next message |

            ```swift
            struct Address: View {
                @State private var name = ""
                @State private var street = ""
                @State private var city = ""
                @State private var saved = false

                var body: some View {
                    VStack {
                        TextField($name).placeholder("Name").submitLabel(.next)
                        TextField($street).placeholder("Street").submitLabel(.next)
                        TextField($city)
                            .placeholder("City")
                            .submitLabel(.done)
                            .onSubmitted { saved = true }
                        Text(saved ? "Saved" : "Not saved")
                    }
                    .spacing(8)
                }
            }
            ```

            Next goes to the field the page reads next: in the order it is written, across a row and then down, past a field
            hidden or disabled. A field is a `TextField`, a `SearchField` or a `TextEditor`: a date picker, a toggle and a button
            are passed over. After the last one it stays. No handler and no handle is needed for it.

            A [TextEditor](../TextEditor.md) has no submission: Return is a new line there. While a field is being typed into,
            Return is the field's, so the window's [main button](../../interface/keyboard.md#a-buttons-role) does not take it:
            do the same work in `.onSubmitted`.

            ## Where platforms differ

            - A Mac, Windows and GNOME show no word for the key. `.next` hands the keyboard on all the same.
            - On a page's bar a search submits, and hands the keyboard to no next field.
            """#),

        (KeyboardElementContract.self, #"""
            ## Keys while the user types

            Use `.onKeyPressed` to handle specific keys while a field has focus. In this example the arrows move
            through suggestions, Return accepts the highlighted city and Escape clears the text.

            ```swift
            struct Lookup: View {
                private let cities = ["Gdańsk", "Gdynia", "Sopot"]
                @State private var query = ""
                @State private var row = 0

                var body: some View {
                    VStack {
                        TextField($query)
                            .placeholder("City")
                            .isTextPredictionEnabled(false)
                            .onKeyPressed([.upArrow, .downArrow, .escape]) { press in
                                switch press.key {
                                case .escape: query = ""
                                case .upArrow: row = max(0, row - 1)
                                default: row = min(cities.count - 1, row + 1)
                                }
                            }
                            .onSubmitted { query = cities[row] }
                        ForEach(0..<cities.count) { index in
                            Text(cities[index]).font(.weight(index == row ? .bold : .regular))
                        }
                    }
                    .spacing(4)
                }
            }
            ```

            The field takes a key it names before it types it or moves the caret, and before a shortcut stating the same key.
            Every other key goes on as before. `press.modifiers.contains(.shift)` tells Shift-Tab from Tab. The keys are letters
            and digits, written as `"a"`, and `.return`, `.escape`, `.delete`, `.tab`, `.space`, the arrows, `.home`, `.end`,
            `.pageUp`, `.pageDown` and `.f1` to `.f12`.

            ## What it does not hear

            | You want | Write |
            | --- | --- |
            | a key with Command, Control or Alt | a [shortcut](ShortcutElement.md) |
            | a key while no field has the keyboard | a shortcut of a bare key, `.keyboardShortcut(.escape, modifiers: [])` |
            | Return, to send | `.onSubmitted` ([SubmitElement](SubmitElement.md)) |
            | each change of the words | `.onTextChanged`: a phone's keyboard on the screen has few such keys |

            Say `.isTextPredictionEnabled(false)` beside the arrows and Escape, as above: a word the platform suggests in the
            field takes them first. A `SearchField` written with `.onKeyPressed` is in the page alone and on no bar. [A
            field's keys](../../interface/keyboard.md#a-fields-keys) has the rest: what a Japanese or a Chinese input method
            takes, and what an on-screen keyboard sends.

            [Split dividers](../SplitDivider.md) also respond to keys. The split handles them automatically.
            Use `divider.isFocused` to draw a focus indicator in your custom divider.
            """#),

        (FocusElementContract.self, #"""
            ## Who holds the keyboard

            The keyboard is on one element of a window at a time. Read it into a state with `.isFocused(into:)`, and move it
            through the element's [handle](../../interface/handles.md):

            ```swift
            struct Rename: View {
                @State private var title = "Untitled"
                @State private var field = Control<TextField>()
                @State private var editing = false

                var body: some View {
                    VStack {
                        TextField($title)
                            .control(field)
                            .isFocused(into: $editing)
                        Button("Rename", policy: .ignoreWhileRunning) { _ = try await field.focus() }
                            .isEnabled(!editing)
                        Button("Done", policy: .ignoreWhileRunning) { try await field.unfocus() }
                            .isEnabled(editing)
                    }
                    .spacing(8)
                }
            }
            ```

            `into:` says which way the value goes: the platform writes the state. Writing `editing = true` yourself moves
            nothing, and the next report replaces it.

            `focus()` answers `true` when the element took the keyboard and `false` when it refused, as a disabled one does.
            Called before the view is shown, or through a handle pinned on nothing, it throws `StateUIError.controlOnNoView`.
            [Focus the first invalid field](../../authoring/validated-form.md) uses it in a form, with its test.

            ## Putting the keyboard away

            Where you do not know which field has it, ask the window. It answers `true` when something let the keyboard go:

            ```swift
            struct Form: View {
                @Environment(\.window) private var window
                @State private var name = ""
                @State private var notes = ""

                var body: some View {
                    VStack {
                        TextField($name).placeholder("Name")
                        TextEditor($notes).height(120)
                        Button("Close the keyboard", policy: .ignoreWhileRunning, action: closeKeyboard)
                    }
                    .spacing(8)
                }

                private func closeKeyboard() async throws {
                    try await window.hideOnScreenKeyboard()
                }
            }
            ```

            ## Its look, and the panel around it

            `.controlState(.focused) { $0.stroke(.accent) }` says how a control looks while it has the keyboard, on the control
            or in its style. A layout tells whether the keyboard is anywhere in it, `.onFocusWithinChanged { inside in … }`:
            which of two panels is in use ([LayoutElement](LayoutElement.md)).

            ## Where platforms differ

            - On iPhone, iPad and Android, text fields accept focus. Calling `focus()` on a `Button`, `Toggle`,
              `Slider` or `Picker` returns `false`.
            - Only GNOME supports `focus()` on a `ScrollView`. On iPhone and iPad an `ItemsView` itself refuses focus.
              On iPad the user can still move between [rows in a single-selection list](../ItemsView.md#where-platforms-differ)
              with the arrow keys and open one with Return.
            - Windows brings the window forward with the focus. A Mac, an iPad and GNOME leave it where it is, its field ready
              for when the user turns to it.
            """#),

        (RangeElementContract.self, #"""
            ## A number between two ends

            A [Slider](../Slider.md) is for a value set roughly, by hand, and a [Stepper](../Stepper.md) for a small number set
            exactly. Both hold a `Double` between `.minimum`, 0 unless said, and `.maximum`:

            ```swift
            @State var guests = 2.0
            @State var volume = 40.0

            VStack {
                Text("\(Int(guests)) guests, volume \(Int(volume))")
                Stepper($guests).minimum(1).maximum(12)
                Slider($volume).maximum(100)
            }
            .spacing(8)
            ```

            A slider ends at 1 unless told otherwise and a stepper at 100, so a slider of a percentage that never leaves its end
            is missing `.maximum(100)`. An end may come from a state, `.maximum($seats)`.

            `.onValueChanged` runs after each user change updates the binding. For expensive work,
            [wait for a pause](../../interface/composition-and-identity.md#waiting-for-a-pause) with
            `.onChanged(volume, debounce: .milliseconds(300), policy: .cancelPrevious)`. This also handles changes
            from your code and works where sliders do not report [`.onReleased`](PressElement.md).
            """#),

        (ToggleElementContract.self, #"""
            ## On and off

            What a [Toggle](../Toggle.md) shares wherever it is: on a page, in a [menu](../MenuToggle.md), on a
            [bar](../ToolbarToggle.md). Its position is the state it is given, and `.onToggled` hears the user turn it:

            ```swift
            struct Editor: View {
                @State private var locked = false
                @State private var turns = 0

                private var lock: Toggle {
                    Toggle(isOn: $locked) { Label("Lock", icon: locked ? .lock : .unlock) }
                        .onToggled { _ in turns += 1 }
                }

                var body: some View {
                    VStack {
                        lock.kind(.button)
                        Text("Turned \(turns) times")
                    }
                    .toolbar { lock }
                    .contextMenu { lock }
                }
            }
            ```

            The state holds the new position before the handler runs, so do not write it again there. A label that reads the state
            says a picture for each.

            ## Where platforms differ

            - A switch and a check box on a page show their words and no picture, on every platform.
            - Android's and GNOME's menus show no pictures. Android's bar shows the state by its picture alone, so give
              each state its own there.
            """#),

        (ChoiceElementContract.self, #"""
            ## One of several

            What a [Picker](../Picker.md) shares on a page, in a [menu](../MenuPicker.md) and on a bar. You give it values of
            your own and the state holding the chosen one. Places in the list are the library's to count:

            ```swift
            enum Order: String, CaseIterable { case name = "Name", date = "Date" }

            struct Files: View {
                @State private var order = Order.name
                @State private var changes = 0

                private var sorting: Picker {
                    Picker(Order.allCases, selection: $order) { $0.rawValue }
                        .onSelectionChanged { changes += 1 }
                }

                var body: some View {
                    VStack {
                        sorting
                        Text("Sorted by \(order.rawValue), changed \(changes) times")
                    }
                    .contextMenu { sorting }
                }
            }
            ```

            `.onSelectionChanged` is handed nothing: the state already holds the choice, so read it there. It hears the user
            alone, and says nothing when they choose the value already chosen.

            ## Where platforms differ

            - A browser's list shows words alone; so do Android's and GNOME's menus.
            """#),

        (PopupElementContract.self, #"""
            ## The list, the calendar, the clock

            A [Picker](../Picker.md) of the menu kind, a [DatePicker](../DatePicker.md) and a [TimePicker](../TimePicker.md)
            open their choices over the page at the user's press. `.isOpen(_:)` opens them from the application and follows the
            user; `.onOpened` and `.onClosed` hear the user alone.

            Not every platform lets an application do it, and there the words change nothing. So ask before you show a button
            that opens it:

            ```swift
            struct DueDay: View {
                @Environment(\.device) private var device
                @State private var day = LocalDate(year: 2026, month: 7, day: 1)
                @State private var choosing = false

                var body: some View {
                    HStack {
                        DatePicker($day).isOpen($choosing)
                        if device.honors(PopupElementContract.isOpen, on: DatePickerContract.self) {
                            Button("Choose a day") { choosing = true }
                        }
                    }
                    .spacing(8)
                }
            }
            ```

            Closing is not choosing: the user may close it and keep the value. Hear a new value by the control's own event,
            `.onDateChanged`, `.onTimeChanged` or `.onSelectionChanged`.

            ## Where platforms differ

            | Platform | Opens and tells of |
            | --- | --- |
            | Android | all three; it opens a picker's list and leaves closing it to the user |
            | GNOME | the calendar and the clock, not a picker's list |
            | Windows | a picker's list and the calendar, not the clock |
            | Mac | a picker's list alone |
            | iPhone, iPad, Web | none: they open at the user's press |
            """#),
    ]
}
