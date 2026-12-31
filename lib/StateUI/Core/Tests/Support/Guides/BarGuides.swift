// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI

extension ControlDictionary {
    /// The guides of bars and their items.
    /// Design: docs/design/contracts/dictionary.md#guides
    static let barGuides: [Guide] = [
        (ToolbarContract.self, #"""
            ## Two things of one name

            | You write | You get |
            | --- | --- |
            | `.toolbar { … }` on a page's view | the page's actions, on the platform's own bar at its top |
            | `.toolbar(.bottom) { … }` | the same at its foot |
            | `Toolbar { … }` among views | a bar standing where it is written: a panel's tools, an editor's |

            All three hold the same items:

            ```swift
            struct Note: View {
                @State private var text = "Milk"
                @State private var locked = false
                @State private var saved = false

                var body: some View {
                    VStack {
                        Toolbar {
                            Button("Bold") { text = text.uppercased() }
                                .placement(at: .start)
                            Toggle("Lock", isOn: $locked)
                        }
                        TextEditor($text).isReadOnly(locked)
                    }
                    .toolbar {
                        Button("Save") { saved = true }
                    }
                    .toolbar(.bottom) {
                        Text(saved ? "Saved" : "Not saved")
                    }
                }
            }
            ```

            ## What stands on a bar

            | Item | Is |
            | --- | --- |
            | `Button`, `Link` | an action ([ToolbarButton](ToolbarButton.md)) |
            | `Toggle` | a setting ([ToolbarToggle](ToolbarToggle.md)) |
            | `Menu` | a button opening a menu |
            | `Picker` | a button saying the value chosen, opening the others |
            | `Text`, `Label` | words ([ToolbarLabel](ToolbarLabel.md)) |
            | `SearchField` | a search ([ToolbarSearchField](ToolbarSearchField.md)) |
            | `Spacer` | room ([ToolbarSpacer](ToolbarSpacer.md)) |
            | `ToolbarGroup` | several together, on one ground ([ToolbarGroup](ToolbarGroup.md)) |

            ## Where an item stands

            `.placement(at:)` puts it at the bar's `.start`, its `.end` - unsaid - or behind `.overflow`, the bar's More menu. An item
            in the overflow is an entry of that menu:

            ```swift
            struct Message: View {
                @State private var said = "A message"

                var body: some View {
                    Text(said)
                        .toolbar {
                            Button("Close") { said = "Closed" }
                                .placement(at: .start)
                            Button("Reply") { said = "Replying" }
                            Button("Delete") { said = "Deleted" }
                                .placement(at: .overflow)
                                .role(.destructive)
                        }
                }
            }
            ```

            In a sidebar view `.placement(.sidebar)` puts it over the sidebar.

            ## The look

            `.barBackground`, `.barForegroundColor`, `.barItemLook` and `.barGroupSpacing` on a `Toolbar`, or in a
            `Style<Toolbar>`, dress the bar in content. A page's bar takes the same words from the stack or the tabs around it.

            ## Where platforms differ

            - A page's bar is the platform's own and keeps its items' look. The Web, where StateUI draws the bar, takes styles for
              every item: `Style<Button>(.toolbarButton)`.
            - On a Mac a `Toolbar` in content takes `.plain`, `.glass` and `.rounded`. The default is plain.
              A group shares one background. The window toolbar keeps the system's appearance.
            - On an iPhone and an iPad a `Toolbar` takes `.barItemLook(.plain)` or `.glass`.
            - A sheet has a bar at its top only with a `NavigationStack` in it.
            """#),

        (ToolbarGroupContract.self, #"""
            ## Several on one ground

            A group holds items that belong together: the platform draws them on one piece of glass or one capsule. An item written
            alone is a group of one.

            ```swift
            struct Editor: View {
                @State private var text = "Words"
                @State private var copied = ""

                var body: some View {
                    TextEditor($text)
                        .toolbar {
                            ToolbarGroup {
                                Button("Cut") {
                                    copied = text
                                    text = ""
                                }
                                Button("Copy") { copied = text }
                                Button("Paste") { text += copied }
                                    .isEnabled(!copied.isEmpty)
                            }
                            .placement(at: .start)
                            Button("Clear") { text = "" }
                        }
                }
            }
            ```

            `.placement` places the whole group; `order:` arranges groups at the same edge, lower first. Behind `.overflow` a group is
            a section of the menu. A group holds items alone: no group, no search and no `Spacer`.

            ## With a sidebar

            ```swift
            struct Mail: View {
                @State private var shown = true
                @State private var folders = 2

                var body: some View {
                    SidebarView {
                        Text("\(folders) folders").pageTitle("Mail")
                    } detail: {
                        Text("Inbox").pageTitle("Inbox")
                    }
                    .showsSidebar($shown)
                    .toolbar {
                        Button("New folder") { folders += 1 }
                            .placement(.sidebar)
                            .hidesWithSidebar(true)
                    }
                }
            }
            ```

            `.placement(.sidebar)` puts it over the sidebar, and `.hidesWithSidebar(true)` takes it away with it; without that it
            moves over the detail.
            """#),

        (ToolbarButtonContract.self, #"""
            ## An action on the bar

            A `Button` in `.toolbar { }` is the page's action, the same button a page or a menu shows. With a picture it shows the
            picture alone, and its words name it to a screen reader:

            ```swift
            struct List: View {
                @State private var items = 3
                @State private var edited = false

                var body: some View {
                    Text("\(items) items")
                        .toolbar {
                            Button {
                                items += 1
                                edited = true
                            } label: {
                                Label("Add", icon: .add)
                            }
                            Button("Save") { edited = false }
                                .isEnabled(edited)
                                .keyboardShortcut("s")
                        }
                }
            }
            ```

            `.shows(.textAndIcon)` asks for the words beside the picture, `.shows(.textOnly)` for the words alone.

            A `Link` is an action opening its address. A `Menu` opens entries at a press, and `.menu` on a button adds them beside its
            own action:

            ```swift
            struct Report: View {
                @State private var said = "Report"

                var body: some View {
                    Text(said)
                        .toolbar {
                            Menu("Share") {
                                Button("Mail") { said = "Mailed" }
                                Button("Print") { said = "Printed" }
                            }
                            Button("Export") { said = "Exported" }
                                .menu { Button("As PDF") { said = "Exported as PDF" } }
                        }
                }
            }
            ```

            Give items an `.id` where they come and go. Where each is, and what sits behind More, is on [Toolbar](Toolbar.md).

            ## Where platforms differ

            - An iPhone and an iPad show a picture or words on a bar, never both; a Mac leaves that to the user.
            - iOS and Windows open a split button's menu at a held press; Android puts it behind the overflow.
            - Android has no start beside the way back: an item at the start is the first of the actions.
            - The button's own colors and shape are drawn on the Web alone; elsewhere it looks as the platform's.
            """#),

        (ToolbarToggleContract.self, #"""
            ## A setting on the bar

            A `Toggle` in `.toolbar { }` is the platform's two-state button. Give it a picture, and another for off where the look of
            the button alone would not say it:

            ```swift
            struct Editor: View {
                @State private var preview = false
                @State private var text = "# Title"

                var body: some View {
                    HStack {
                        TextEditor($text)
                        if preview { Text(text) }
                    }
                    .toolbar {
                        Toggle(isOn: $preview) { Label("Preview", icon: .preview) }
                    }
                }
            }
            ```

            A label that reads the state says a picture for off too, `Label("Pin", icon: pinned ? .lock : .unlock)`;
            `.keyboardShortcut("p")` turns it from the keyboard, and behind the overflow it is checked or not. Its form and its tint are
            the page's and stay behind ([Toggle](Toggle.md)).

            ## Where platforms differ

            - Android's bar shows the state by the picture alone: give each state its own there.
            """#),

        (ToolbarLabelContract.self, #"""
            ## Words on the bar

            A `Text`, or a `Label` with a picture, says something nobody presses: how many, how far, whether it is saved.

            ```swift
            struct Inbox: View {
                @State private var unread = 3
                @State private var status = "Synced"

                var body: some View {
                    Button("Read one") { unread = max(0, unread - 1) }
                        .toolbar(.bottom) {
                            Label("\(unread) unread", icon: .mail)
                                .placement(at: .start)
                            Text($status)
                        }
                }
            }
            ```

            Words from a state change with it alone. Their place is said as every item's, `.placement(at:)`; a handler or a gesture on
            them keeps them off the bar, and the log says so. The page's name is `.pageTitle`, not words on its bar.
            """#),

        (ToolbarSearchFieldContract.self, #"""
            ## A search on the bar

            A `SearchField` in a page's toolbar is where the platform searches: under the title, in the title bar, or as a
            magnifier that opens. `.toolbar(.searchEdge)` chooses the bar for it, an iPhone's foot and the top elsewhere:

            ```swift
            struct Notes: View {
                @State private var query = ""
                private let titles = ["Groceries", "Trip", "Ideas"]

                private var found: [String] {
                    query.isEmpty ? titles : titles.filter { $0.lowercased().contains(query.lowercased()) }
                }

                var body: some View {
                    ItemsView(found) { Text($0).padding(12) }
                        .emptyView { Text("Nothing about \(query)") }
                        .pageTitle("Notes")
                        .toolbar(.searchEdge) {
                            SearchField($query).placeholder("Search notes")
                        }
                }
            }
            ```

            The typing lands on the state, and the page reading it follows. `.onSubmitted` hears Return.
            Use `.isFocused(into: $searching)` to react before the first letter and when the field
            gives up the keyboard. Clearing the text alone keeps the search active.
            A `Control<SearchField>` pinned with `.control(field)` can ask the field for focus
            or give it up. Check the result of `focus()` when the platform folds the field.

            `.collapses(.always)` starts an empty search as a magnifier even on a wide bar.
            Open it and type a few letters. Deleting the last letter keeps the field ready for the next one.

            - Click or tap outside the search to end editing. An empty field returns to its magnifier.
              A query stays visible and keeps filtering. This works with a hardware keyboard too.
            - Use the search's Close action or press Escape while editing to clear the filter and end editing.
              A field that normally fits on the bar stays in place. A collapsed one returns to its magnifier.
            - A native text clear button can empty the field while you keep typing. Use focus to track editing
              and the query to filter results.

            A saved query opens the field without requesting the keyboard. Moving the search to another
            bar or returning to its page keeps the filter visible. Use the same binding on both bars.
            While an input method is composing text, it handles Escape first.

            A page has one search on its bars; a second is left out. The field's look and its button that empties it are the bar's.
            Typing heard by `.onTextChanged` keeps the field off the bar: follow the state instead
            ([SearchField](SearchField.md)).
            """#),

        (ToolbarSpacerContract.self, #"""
            ## Room on the bar

            A `Spacer` between items shares the bar's free room, and with a width is a gap of that length:

            ```swift
            struct Player: View {
                @State private var playing = false

                var body: some View {
                    Text(playing ? "Playing" : "Paused")
                        .toolbar(.bottom) {
                            Button("Back") { playing = false }
                            Spacer()
                            Button(playing ? "Pause" : "Play") { playing.toggle() }
                            Spacer().width(12)
                            Button("Stop") { playing = false }
                        }
                }
            }
            ```

            ## Where platforms differ

            - A Mac's bars and the bar at the foot on an iPhone, an iPad and the Web keep room. The others put their items at the
              edges, so say where an item belongs with `.placement(at: .start)`.
            """#),
    ]
}
