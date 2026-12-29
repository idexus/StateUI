// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI

extension ControlDictionary {
    /// The guides of menus and their entries.
    /// Design: docs/design/contracts/dictionary.md#guides
    static let menuGuides: [Guide] = [
        (MenuContract.self, #"""
            ## A menu and its entries

            A `Menu` is words and the entries they open. Where it is written decides what it is:

            | Written | It is |
            | --- | --- |
            | in `.menuBar { }` | a menu of the menu bar |
            | in another menu | a submenu |
            | in `.toolbar { }` | a bar's button opening it |
            | among views | a button opening it ([ButtonMenu](ButtonMenu.md)) |

            ```swift
            struct Files: View {
                @State private var order = "Name"
                @State private var hidden = false
                let recent = ["Report.txt", "Notes.txt"]

                var body: some View {
                    Text("Sorted by \(order)")
                        .menuBar {
                            Menu("File") {
                                Button("Open…") { order = "Name" }
                                    .keyboardShortcut("o")
                                Menu("Open recent") {
                                    recent.map { name in Button(name) { order = name }.id(name) }
                                }
                            }
                            .joins(.file)
                            Menu("View") {
                                Picker(["Name", "Date"], selection: $order)
                                Separator()
                                Toggle("Hidden files", isOn: $hidden)
                            }
                        }
                }
            }
            ```

            Its entries are a `Button`, a `Link`, a `Toggle`, a `Picker`, a `Text`, a `Separator` and a `Menu`; anything else does not
            compile. Entries made from data go in as an array, each with an `.id`. An `if` and `.isVisible($shown)` show and hide one.

            ## A picture

            A menu takes a [`Label`](Label.md) for its words and its picture, as a button does:

            ```swift
            @State var said = ""

            Menu {
                Button("Rename") { said = "rename" }
                Button("Duplicate") { said = "duplicate" }
            } label: {
                Label("More", icon: .more)
            }
            ```

            The picture stands on the button opening the menu, among views and on a bar, and beside a submenu's words. The menu bar
            shows words alone: a picture written there is left out, and the log says so.

            ## Where platforms differ

            - Android's and GNOME's menus show words alone, no pictures.
            """#),

        (MenuBarContract.self, #"""
            ## A page's menus

            `.menuBar` on a page's view declares the menus standing while that page is shown. On the window's page, or on an
            arrangement, they are over every page in it:

            ```swift
            struct Editor: View {
                @State private var text = ""
                @State private var saved = ""

                var body: some View {
                    TextEditor($text)
                        .menuBar {
                            Menu("File") {
                                Button("Save") { saved = text }
                                    .keyboardShortcut("s")
                                    .isEnabled(text != saved)
                            }
                            .joins(.file)
                            Menu("Text") {
                                Button("Clear") { text = "" }
                            }
                        }
                }
            }
            ```

            On a Mac and an iPad `.joins(.file)` puts the entries into the platform's own File menu, whatever yours is called; so do
            `.edit`, `.view`, `.window` and `.help`, the cases of `StandardMenu`. Elsewhere it is a menu like any of yours.
            On iPhone and Android, select text in the field to use system editing commands.

            A menu with the `.id` of one declared further out joins it, and an entry with the `.id` of one there takes its place while
            its page is shown: the window's disabled Save becomes the document's own.

            Declare a menu where its commands act. Nothing should be reachable by a menu alone: show the same action on the page or on
            its bar.

            ## Where platforms differ

            - On iPhone, More in the top bar lists the page's menus after its toolbar actions. A page with only
              menus gets a bar for them. On iPad the menus appear in the system menu bar.
            - Android lists the menus in the top bar's overflow. A standalone page needs a toolbar action
              or a search field to show that bar.
            - On Windows the bar is in the window, on GNOME the menus are in the header bar's main menu, both only while a page
              declares one.
            """#),

        (ContextMenuContract.self, #"""
            ## The menu of one thing

            `.contextMenu` on any view offers what can be done with it: the secondary click on a desktop, a long press under a finger.

            ```swift
            struct Photo: View {
                @State private var name = "Beach"
                @State private var starred = false

                var body: some View {
                    Text(starred ? "★ \(name)" : name)
                        .padding(12)
                        .contextMenu {
                            Toggle("Starred", isOn: $starred)
                            Button("Rename") { name = "Sunset" }
                            Separator()
                            Button("Delete") { name = "" }
                                .role(.destructive)
                        }
                }
            }
            ```

            On a list's item it is that item's own, and an iPhone and an iPad offer its commands as swipe actions too:

            ```swift
            struct Inbox: View {
                @State private var messages = ["Anna", "Jan", "Ola"]

                var body: some View {
                    ItemsView(messages) { sender in
                        Text(sender)
                            .padding(12)
                            .contextMenu {
                                Button("Archive") { messages.removeAll { $0 == sender } }
                            }
                    }
                }
            }
            ```

            A menu that opens at a press is a [Menu](ButtonMenu.md). Nobody sees that a context menu is there, so keep what matters in
            sight too.

            ## Where platforms differ

            - On a disabled view a Mac and the Web open the menu with its entries dimmed; elsewhere it does not open.
            - Android's and GNOME's show words alone, no pictures.
            """#),

        (MenuItemContract.self, #"""
            ## A command

            A `Button` in a menu is its command: its words, its picture, its shortcut and its action, the same button a page shows.

            ```swift
            struct Document: View {
                @State private var pages = 1

                var body: some View {
                    Text("\(pages) pages")
                        .menuBar {
                            Menu("Edit") {
                                Button {
                                    pages += 1
                                } label: {
                                    Label("Add a page", icon: .add)
                                }
                                .keyboardShortcut("n", modifiers: [.primary, .shift])
                                Button("Remove the last") { pages -= 1 }
                                    .isEnabled(pages > 1)
                                    .role(.destructive)
                                Link("How pages work", address: "https://example.com/pages")
                            }
                            .joins(.edit)
                        }
                }
            }
            ```

            It needs words. Its form, its colors and its `content:` are the page's and stay behind. A button with a `.menu` of its own
            becomes a submenu whose first entry is its action. A setting is a [Toggle](MenuToggle.md), a choice a
            [Picker](MenuPicker.md).

            ## Where platforms differ

            - Android's and GNOME's menus draw no picture, and GNOME's marks no entry as destructive.
            - iOS shows a shortcut in the menu bar alone, never in a context menu.
            """#),

        (MenuToggleContract.self, #"""
            ## A setting in a menu

            A `Toggle` in a menu is an entry with the platform's check. Choosing it turns the state over, before `.onToggled` hears it:

            ```swift
            struct Drawing: View {
                @State private var grid = true
                @State private var snap = false

                var body: some View {
                    Text(grid ? "Grid shown" : "No grid")
                        .contextMenu {
                            Toggle("Show grid", isOn: $grid)
                                .keyboardShortcut("g")
                            Toggle("Snap to grid", isOn: $snap)
                                .isEnabled(grid)
                        }
                }
            }
            ```

            It is the page's own [Toggle](Toggle.md): its form and its tint stay behind, its words, picture and shortcut come. One
            value of several is a [Picker](MenuPicker.md).
            """#),

        (MenuPickerContract.self, #"""
            ## A choice in a menu

            A `Picker` in a menu is a group of entries with the selected one checked. A `Text` before it heads the group, and a `Menu`
            around it makes it a submenu:

            ```swift
            enum Sort: String, CaseIterable { case name = "Name", date = "Date", size = "Size" }

            struct Files: View {
                @State private var sort = Sort.name
                @State private var zoom = 100

                var body: some View {
                    Text("By \(sort.rawValue), \(zoom) %")
                        .contextMenu {
                            Text("Sort by")
                            Picker(Sort.allCases, selection: $sort) { $0.rawValue }
                            Separator()
                            Menu("Zoom") {
                                Picker([50, 100, 200], selection: $zoom) { "\($0) %" }
                            }
                        }
                }
            }
            ```

            It is the page's own [Picker](Picker.md), without its form and its placeholder. Two one after the other want a `Separator`
            between them.
            """#),

        (MenuHeadingContract.self, #"""
            ## Words over a group

            A `Text` in a menu heads the entries after it, up to the next `Separator`. Nobody can choose it:

            ```swift
            @State var size = "M"

            Text("Shirt, size \(size)")
                .contextMenu {
                    Text("Size")
                    Picker(["S", "M", "L"], selection: $size)
                }
            ```

            Its words may come from a state; its look is the menu's.

            ## Where platforms differ

            - Android and Windows draw a line there and leave the words out, as the iPad's menu bar does.
            """#),

        (MenuSeparatorContract.self, #"""
            ## A line in a menu

            A `Separator` parts the entries before it from those after. One at the start, at the end or right after another is not
            drawn, so an entry that is hidden leaves no stray line:

            ```swift
            @State var chosen = ""
            @State var canDelete = false

            Text(chosen)
                .contextMenu {
                    Button("Open") { chosen = "open" }
                    Separator()
                    if canDelete {
                        Button("Delete") { chosen = "delete" }
                    }
                }
            ```
            """#),
    ]
}
