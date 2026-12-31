// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI

extension ControlDictionary {
    /// The guides of what an element does when it is chosen, pressed, pointed at or found.
    /// Design: docs/design/contracts/dictionary.md#guides
    static let tierActionGuides: [Guide] = [
        (ClickElementContract.self, #"""
            ## Choosing it

            A [Button](../Button.md) takes what choosing it does in its initializer, on a page, in a menu and on a bar alike. It
            is chosen by a click, a tap, its [keys](ShortcutElement.md) or a screen reader, and the one action hears them all:

            ```swift
            @State var saved = false

            Button(saved ? "Saved" : "Save") { saved = true }
            ```

            `.onClicked` is a [Link](../Link.md)'s, whose choosing opens its address. It hears what else the click means, once
            the address has been handed to the system:

            ```swift
            @State var read = false

            VStack {
                Link("Terms of use", address: "https://example.com/terms")
                    .onClicked { read = true }
                Text(read ? "Opened" : "Not read yet")
            }
            ```

            A button has no `.onClicked`: write the action first, `Button("Save") { … }`. An action that awaits says what
            another click does meanwhile, `Button("Save", policy: .ignoreWhileRunning)` ([when the event comes
            again](../../interface/concurrency.md#when-the-event-comes-again)).
            """#),

        (PressElementContract.self, #"""
            ## While it is held

            `.onPressed` runs as the press begins and `.onReleased` as it ends, wherever the pointer ends up. They are for what
            lasts as long as the press: a recording, a preview, a value to save once the hand lets go.

            ```swift
            @State var level = 0.5
            @State var saved = 0.5
            @State var recording = false
            @State var takes = 0

            VStack {
                Button(recording ? "Recording" : "Hold to record, \(takes) so far") { takes += 1 }
                    .onPressed { recording = true }
                    .onReleased { recording = false }
                Slider($level)
                    .onReleased { saved = level }
                Text("Saved \(saved)")
            }
            .spacing(8)
            ```

            A command belongs in the button's action, which runs only when the press ends on the button: the user who slides
            away has changed their mind. How it looks while held is `.controlState(.pressed)`, with no handler:
            `.controlState(.pressed) { $0.opacity(0.7) }`. A press held for its own meaning, on any view, is `.onLongPressed`
            ([long press](../../interface/gestures.md#long-press)).

            ## Where platforms differ

            - GNOME and Windows do not tell that a slider is held: save in `.onValueChanged`, or a moment after the last
              change, `.onChanged(level, policy: .cancelPrevious)` with a `Task.sleep` first.
            - On a bar or in a menu a button has its action alone: with either of these two written on it, it is left out, and the
              log says so. Its pressed look is the platform's there; in a browser a bar's button takes
              `.controlState(.pressed)` too.
            """#),

        (HoverElementContract.self, #"""
            ## Under the pointer

            `.onPointerEntered` and `.onPointerExited` hear a mouse, a trackpad or a pen come over a view and leave it:

            ```swift
            struct Row: View {
                @State private var over = false
                @State private var removed = false

                var body: some View {
                    HStack {
                        Text(removed ? "Removed" : "Report.pdf")
                        Spacer()
                        Button("Remove") { removed = true }
                            .opacity(over ? 1 : 0.3)
                    }
                    .padding(12)
                    .onPointerEntered { over = true }
                    .onPointerExited { over = false }
                }
            }
            ```

            A finger never hovers, so nothing may be reached by hovering alone: the button above is dimmed, not gone. For a look
            and nothing more write `.controlState(.hovered) { $0.background(.gray.opacity(0.12)) }`, on the view or in a style,
            which needs no state. Words that explain are a `.tooltip` ([tooltips](../../interface/accessibility.md#tooltips)),
            and where in the view the pointer is, `.onPointerMoved` ([pointer](../../interface/gestures.md#pointer)).

            ## Where platforms differ

            - The items of a page's bar tell of the pointer on the Web alone.
            - On Windows a web view tells of no pointer: its page takes it.
            """#),

        (EnabledElementContract.self, #"""
            ## Turned off

            `.isEnabled(false)` keeps an element in its place, dimmed as the platform dims it, and deaf to the user. Say it by
            the condition itself:

            ```swift
            struct Message: View {
                @State private var text = ""
                @State private var sending = false

                var body: some View {
                    VStack {
                        TextEditor($text).height(120)
                        Button("Send", policy: .ignoreWhileRunning, action: send)
                            .isEnabled(!text.isEmpty)
                    }
                    .spacing(8)
                    .isEnabled(!sending)
                }

                private func send() async throws {
                    sending = true
                    defer { sending = false }
                    try await Task.sleep(for: .seconds(1))
                    text = ""
                }
            }
            ```

            On a layout it turns off everything inside, the bar's actions and the menu entries declared there too. A view
            further in cannot turn itself on again. From a state, `.isEnabled($ready)`, it changes with no view built again.

            A disabled element still takes the touch and does nothing with it. A view the touch should pass through says
            `.ignoresInput(true)` ([VisualElement](VisualElement.md)). Say near a disabled button what is missing: it answers no
            press, so it cannot explain itself.

            ## Where platforms differ

            - On Windows a web view stays in use whatever the tree says.
            - A disabled view's [context menu](../ContextMenu.md) opens dimmed on a Mac and the Web, and not at all elsewhere.
            """#),

        (ShortcutElementContract.self, #"""
            ## Keys for a command

            `.keyboardShortcut("s")` presses the button from the keyboard while its window is in front: Command and S on Apple's
            platforms, Control and S elsewhere. Say more keys with `modifiers:`, and none for a bare key:

            ```swift
            struct Editor: View {
                @State private var text = ""
                @State private var saves = 0
                @State private var preview = false

                var body: some View {
                    VStack {
                        TextEditor($text).height(120)
                        Text(preview ? "Preview, saved \(saves) times" : "Saved \(saves) times")
                    }
                    .toolbar {
                        Button("Save") { saves += 1 }
                            .keyboardShortcut("s")
                        Toggle("Preview", isOn: $preview)
                            .keyboardShortcut("p", modifiers: [.primary, .shift])
                        Button("Refresh") { text = "" }
                            .keyboardShortcut(.f5, modifiers: [])
                    }
                }
            }
            ```

            `.primary` is Command or Control, whichever the platform uses, and is held unless you say otherwise; `.shift` and
            `.alt` add to it. A shortcut works in sight of the user: a disabled button and one on a page beneath another take
            none.

            ## Two alike, and keys already taken

            - Two controls may state the same keys: the one nearest the field in use takes them, so each of two panels can have
              its own Save. Where neither is nearer, the log says so and you cannot tell which acts.
            - An entry of a context menu shows its keys and does not answer them. Put the command in the menu bar or on a bar
              too.
            - A bare key is a field's while the user types in it.
            - Return and Escape come by a [button's role](../../interface/keyboard.md#a-buttons-role), `.primary` and `.cancel`.

            [A shortcut](../../interface/keyboard.md#a-shortcut) has the whole of it. Keys heard while typing are a field's own
            ([KeyboardElement](KeyboardElement.md)).

            ## Where platforms differ

            - On iPhone and iPad the system handles menu bar shortcuts. The iPhone also lists the commands in More.
            """#),

        (ActionElementContract.self, #"""
            ## A command in a menu, on a bar

            A [Button](../Button.md) written in a menu or on a bar is a command there. `.role(.destructive)` marks one that
            loses something, in the color the platform warns in:

            ```swift
            struct Attachment: View {
                @Environment(\.window) private var window
                @State private var name: String? = "Report.pdf"

                var body: some View {
                    Text(name ?? "Nothing attached")
                        .contextMenu {
                            Button("Rename") { name = "Summary.pdf" }
                            Button("Remove", policy: .ignoreWhileRunning, action: remove)
                                .role(.destructive)
                        }
                }

                private func remove() async throws {
                    if try await window.confirm("Remove the file?", accept: "Remove") { name = nil }
                }
            }
            ```

            The role marks the command and asks nothing: the question is yours, as above. A role that names the window's main button,
            `.primary` or `.cancel`, belongs to a button on a page ([its role](../../interface/keyboard.md#a-buttons-role)).

            ## Where platforms differ

            - GNOME's menus mark no entry.
            """#),

        (ButtonMenuElementContract.self, #"""
            ## More commands beside one

            `.menu` splits a [Button](../Button.md): a press on it is its own action, and an arrow beside it opens the rest. Use
            it where one of the commands is what the user nearly always wants:

            ```swift
            @State var said = "Not sent"

            VStack {
                Button("Send") { said = "Sent" }
                    .menu {
                        Button("Send tomorrow") { said = "Waits for tomorrow" }
                        Button("Save as a draft") { said = "A draft" }
                    }
                Text(said)
            }
            .spacing(8)
            ```

            A button whose press only opens the entries is a [Menu](../ButtonMenu.md), and `.showsMenuArrow(false)` takes its
            arrow away where a picture says it already. Entries opened by a long press or the other mouse button are a [context
            menu](../ContextMenu.md). In a menu, a button with a `.menu` becomes a submenu whose first entry is its action.

            ## Where platforms differ

            - On a bar Android puts the menu of a split button behind the overflow, and an iPhone and an iPad open it by a held
              press with no arrow.
            """#),

        (ControlContentElementContract.self, #"""
            ## Views of your own in a control

            A button, a toggle and a link can show a card in place of their words. The closure comes after what the control is
            for, and the words stay as its name:

            ```swift
            @State var opened = 0

            Button("My account") {
                opened += 1
            } content: {
                HStack {
                    VStack {
                        Text("My account")
                        Text("Opened \(opened) times").font(.caption)
                    }
                    Spacer()
                    Image(.forward)
                }
            }
            ```

            Everything about it - what it may hold, how a part follows the press, what a menu and a bar show instead - is on
            [its own page](../ControlContent.md). Words with a picture beside them need none of this: they are a
            [Label](../Label.md).
            """#),

        (RefreshElementContract.self, #"""
            ## Pulled for what is new

            A [ScrollView](../ScrollView.md) and an [ItemsView](../ItemsView.md) offer the platform's pull once they hear it
            with `.onRefreshRequested`. `.isRefreshing` holds the spinner: the pull writes true before the handler runs, and you
            write false when what is shown is fresh.

            ```swift
            struct Inbox: View {
                @State private var mail = ["Welcome"]
                @State private var refreshing = false
                @State private var fetching = Gate(.ignoreWhileRunning)

                var body: some View {
                    ItemsView(mail) { Text($0).padding(12) }
                        .isRefreshing($refreshing)
                        .onRefreshRequested(policy: .through(fetching), refresh)
                        .toolbar {
                            Button("Refresh", policy: .through(fetching), action: refresh)
                        }
                }

                private func refresh() async throws {
                    refreshing = true
                    defer { refreshing = false }
                    try await Task.sleep(for: .seconds(1))
                    mail.insert("Message \(mail.count)", at: 0)
                }
            }
            ```

            - Without `.isRefreshing` the spinner goes at once, before the work is done. Without the write of false it never
              goes: `defer` writes it on every way out, an error's too.
            - The pull and the button pass through one [`Gate`](../../interface/concurrency.md#one-gate-for-several). With a
              policy each, both could fetch at once, and the first to end would take the other's spinner away.
            - Writing true yourself shows a refresh you began and runs no handler, so the button above calls the work itself.
            - `.isRefreshEnabled(false)` withholds the pull while there is nothing to refresh.
            - An empty list keeps its pull, over its `.emptyView` too.

            ## Where platforms differ

            - An iPhone, an iPad and Android have the pull on both, and Windows on a scroller, not on a list.
            - A Mac, GNOME and a browser have none. Keep the button, as above, or a menu entry.
            """#),

        (AutomationElementContract.self, #"""
            ## A name for a test

            `.accessibilityIdentifier(_:)` is the name a test finds the element by. It is never shown and never read aloud, so
            it stays the same when the words are changed or translated:

            ```swift
            struct Counter: View {
                @State private var count = 0

                var body: some View {
                    VStack {
                        Text("\(count)").accessibilityIdentifier("counter.value")
                        Button("Add one") { count += 1 }
                            .accessibilityIdentifier("counter.add")
                    }
                    .spacing(8)
                }
            }
            ```

            A test then writes `window.element("counter.add")` ([finding a view](../../interface/testing.md#finding-a-view)).
            A name belongs to one element of a window: a test that finds two fails and names it. In a list give each row its
            own, `"mail.\(message.id)"`.

            It is not `.id`, which says which view goes on when the views around it change
            ([identity](../../interface/composition-and-identity.md#identity-which-view-goes-on)), nor `.accessibilityLabel`,
            which a screen reader reads.

            ## Where platforms differ

            A test window finds every name. A tool that drives the running application from outside does not:

            - GNOME tells such a tool no identifier.
            - An entry of an Android menu or bar and an item of a Mac's toolbar hold none: find them by their words.
            """#),
    ]
}
