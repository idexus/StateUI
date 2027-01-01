// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI

extension ControlDictionary {
    /// The guides of what the user types into.
    /// Design: docs/design/contracts/dictionary.md#guides
    static let fieldGuides: [Guide] = [
        (TextFieldContract.self, #"""
            ## The text

            Pass a binding to edit a single line of text. `TextField($name)` displays `name` and writes each edit back to it.

            ```swift
            @State var name = ""

            VStack {
                TextField($name)
                    .placeholder("Your name")
                    .accessibilityLabel("Name")
                Text(name.isEmpty ? "Who are you?" : "Hello, \(name)")
            }
            ```

            Type your name. The greeting reads `name`, so the stack runs its content closure again for each edit.
            For a plain preview, replace the greeting with `Text($name)`. Both controls then update through the
            [binding](../concepts/state-and-reactivity.md#selecting-a-reactive-path) without rebuilding the stack.

            The placeholder disappears as soon as you type. Give the field a visible label or an `.accessibilityLabel`
            for screen readers. Use `.maximumLength(40)` to limit input to 40 characters.

            ## What it is for

            `.inputPurpose(_:)` picks the keyboard, the checking and what the platform fills in; `.isPassword(true)` hides the words:

            ```swift
            @State var email = ""
            @State var password = ""
            @State var code = ""

            VStack {
                TextField($email).placeholder("Email").inputPurpose(.email)
                TextField($password).placeholder("Password").isPassword(true).inputPurpose(.newPassword)
                TextField($code).placeholder("Code from the message").inputPurpose(.oneTimeCode)
            }
            .spacing(8)
            ```

            `.textCase(.uppercase)`, `.isSpellCheckEnabled(false)` and `.isTextPredictionEnabled(false)` suit a serial number. A
            number is text until you read it:

            ```swift
            @State var amount = "12"

            HStack {
                TextField($amount).inputPurpose(.numeric).width(120)
                Text(Double(amount).map { "\($0 * 2)" } ?? "Not a number")
            }
            .spacing(8)
            ```

            ## Return, and the next field

            `.onSubmitted` hears Return. `.submitLabel(.next)` hands the keyboard to the next field of the page by itself
            ([SubmitElement](tiers/SubmitElement.md)):

            ```swift
            @State var name = ""
            @State var city = ""
            @State var sent = false

            VStack {
                TextField($name).placeholder("Name").submitLabel(.next)
                TextField($city)
                    .placeholder("City")
                    .submitLabel(.send)
                    .onSubmitted { sent = true }
                Text(sent ? "Sent" : "Ready to send")
            }
            .spacing(8)
            ```

            ## Hearing the user

            `.onTextChanged` runs after each user edit updates the binding. Assigning a value in your code updates the
            field without calling this handler.

            ```swift
            @State var title = "Draft"
            @State var edits = 0

            VStack {
                TextField($title).onTextChanged { _ in edits += 1 }
                Text("Edits: \(edits)")
                Button("Reset") { title = "Draft" }
            }
            ```

            Type a letter, then press **Reset**. Only typing increments the count. To include changes from your code,
            [watch the value with `.onChanged`](../interface/composition-and-identity.md#reacting-to-a-changed-value).

            ## The keyboard and the caret

            `.isFocused(into: $editing)` says whether the field holds the keyboard. A handle gives it the keyboard:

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
                    }
                }
            }
            ```

            `.selection($range)` carries the caret and the selected words both ways ([TextInput](tiers/TextInput.md)).
            `.onKeyPressed([.upArrow, .downArrow])` hears keys while the field holds the keyboard, for a list of suggestions
            ([KeyboardElement](tiers/KeyboardElement.md)).

            ## Its look

            `.stroke`, `.lineWidth` and `.shape` draw a frame of your own in place of the platform's, over `.background`:

            ```swift
            @State var note = ""

            TextField($note)
                .placeholder("Note")
                .placeholderColor(.gray)
                .background(.white)
                .shape(.roundedRectangle(10))
                .stroke(.lightGray)
                .lineWidth(1)
                .controlState(.focused) { $0.stroke(.accent) }
            ```

            Several lines are a [TextEditor](TextEditor.md), words to look for a [SearchField](SearchField.md).

            ## Where platforms differ

            - `.showsClearButton(true)` is followed on an iPhone and an iPad alone: elsewhere put a button beside the field where
              emptying it matters ([TextFieldElement](tiers/TextFieldElement.md)).
            - GNOME and Windows fill in no names, passwords or codes, whatever `.inputPurpose` says.
            - Windows' password field keeps no caret, selection, alignment or letter case.
            - Android turns spell checking off with the suggestions, `.isTextPredictionEnabled(false)`, never alone.
            - A desktop shows no caption on Return; `.next` hands the keyboard on all the same.
            """#),

        (SearchFieldContract.self, #"""
            ## Filtering as you type

            Pass `$query` to the search field. Reading `query` in `found` filters the list after each edit.

            ```swift
            struct Fruits: View {
                @State private var query = ""
                private let all = ["Apple", "Banana", "Cherry", "Pear"]

                private var found: [String] {
                    query.isEmpty ? all : all.filter { $0.lowercased().contains(query.lowercased()) }
                }

                var body: some View {
                    VStack {
                        SearchField($query).placeholder("Search fruit")
                        ForEach(found) { Text($0) }
                    }
                    .spacing(8)
                }
            }
            ```

            ## When to start a search

            Use [`.onSubmitted`](tiers/SubmitElement.md) to search when the user presses Return or Search.
            To search after a [pause in typing](../interface/composition-and-identity.md#waiting-for-a-pause), watch
            `query` with `debounce:`. Each edit restarts the delay.

            ```swift
            @State var query = ""
            @State var submitted = ""

            VStack {
                SearchField($query)
                    .placeholder("Search the catalog")
                    .onChanged(query, debounce: .milliseconds(500), policy: .cancelPrevious) { _, text in
                        submitted = text
                    }
                Text(submitted.isEmpty ? "All items" : "Results for \(submitted)")
            }
            ```

            Type several letters quickly. The caption changes once, half a second after your last edit.

            ## On a bar

            Written in `.toolbar(.searchEdge)` it is where the platform searches a page from: at an iPhone's foot, at the top
            elsewhere. `.collapses(.always)` starts an empty search as a magnifier, on a wide bar too:

            ```swift
            @State var query = ""

            Text(query.isEmpty ? "All notes" : "Results for \(query)")
                .pageTitle("Notes")
                .toolbar(.searchEdge) {
                    SearchField($query).placeholder("Search notes").collapses(.always)
                }
            ```

            A bar takes the text, the placeholder, `.isEnabled`, `.onSubmitted` and the name for automation. Its look is the bar's,
            and typing is followed through the state: `.onTextChanged` keeps the field off a bar.

            ## Moving through results

            Keys typed in the field can move a selection below it:

            ```swift
            struct Lookup: View {
                @State private var query = ""
                @State private var row = 0

                var body: some View {
                    VStack {
                        SearchField($query)
                            .onKeyPressed([.upArrow, .downArrow]) { press in
                                row = max(0, row + (press.key == .upArrow ? -1 : 1))
                            }
                        Text("Result \(row + 1)")
                    }
                }
            }
            ```

            ## Where platforms differ

            - GTK and Windows always show their button that empties the field, Android has none, whatever `.showsClearButton` says.
            - A Mac's field keeps its own rounded frame: `.stroke`, `.lineWidth` and `.shape` change nothing there.
            - Windows' field offers no caret and no selection.
            """#),

        (TextEditorContract.self, #"""
            ## Several lines

            An editor edits a `String` of any length. Return is text in it, and it scrolls itself in the height it is given:

            ```swift
            @State var notes = ""

            TextEditor($notes)
                .placeholder("Anything worth remembering")
                .accessibilityLabel("Notes")
                .height(160)
            ```

            `.growsWithText(true)` makes it as tall as its lines instead, between the bounds you give: a message being written.

            ```swift
            struct Composer: View {
                @State private var draft = ""
                @State private var sent: [String] = []

                var body: some View {
                    HStack {
                        TextEditor($draft)
                            .growsWithText(true)
                            .minimumHeight(36)
                            .maximumHeight(140)
                        Button("Send", action: send)
                            .isEnabled(!draft.isEmpty)
                    }
                    .spacing(8)
                }

                private func send() {
                    sent.append(draft)
                    draft = ""
                }
            }
            ```

            At a page's foot, over the keyboard, it is an inset of the page's scroller ([SafeAreaInset](SafeAreaInset.md)).

            ## The selection

            `.selection($range)` carries the caret and the selected words both ways, as a `TextSelection`: where it starts and how
            many characters it holds, counted as a reader sees them.

            ```swift
            struct Editor: View {
                @State private var text = "Read the draft twice."
                @State private var range = TextSelection()

                var body: some View {
                    VStack {
                        TextEditor($text)
                            .selection($range)
                            .height(120)
                        HStack {
                            Button("Select all") { range = TextSelection(start: 0, count: .max) }
                            Button("Go to the end") { range = TextSelection(start: text.count) }
                            Text("\(range.count) selected")
                        }
                        .spacing(8)
                    }
                }
            }
            ```

            ## Hearing the user

            `.onTextChanged` runs for each user edit. To save a draft one second after the last change,
            [watch the text with `debounce:`](../interface/composition-and-identity.md#waiting-for-a-pause).

            ```swift
            @State var text = ""
            @State var saved = ""

            VStack {
                TextEditor($text)
                    .height(120)
                    .onChanged(text, debounce: .seconds(1), policy: .cancelPrevious) { _, draft in
                        saved = draft
                    }
                Text(text == saved ? "Saved" : "Unsaved changes")
            }
            ```

            Undo takes back what the user typed, never what the application wrote.

            ## Read, checked, turned off

            `.isReadOnly(true)` lets the user select and copy and change nothing; `.isEnabled(false)` takes the whole editor out of
            use. `.isSpellCheckEnabled(false)` suits code, with `.font(.monospaced)`:

            ```swift
            let log = "Build started\nBuild complete"

            TextEditor(log)
                .isReadOnly(true)
                .isSpellCheckEnabled(false)
                .font(.monospaced.size(13))
                .height(120)
            ```

            An editor has no Return to submit with, so on a phone the keyboard goes down by a drag of the page's scroller on iOS, by
            Back on Android, or by a button calling `window.hideOnScreenKeyboard()`.

            One line is a [TextField](TextField.md); words nobody edits are a [Text](Text.md).

            ## Where platforms differ

            - Android turns spell checking off with the suggestions, `.isTextPredictionEnabled(false)`, never alone.
            - GNOME and Windows fill in no names, passwords or codes; `.inputPurpose` still sets the keys and the checking there.
            """#),
    ]
}
