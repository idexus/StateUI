// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI

extension ControlDictionary {
    /// The guides of a page and what holds pages.
    /// Design: docs/design/contracts/dictionary.md#guides
    static let pageGuides: [Guide] = [
        (PageContract.self, #"""
            ## What a page is

            Nobody writes a page: a window, a stack, a tab, a sidebar view's halves and a sheet each put the view they show on one.
            The view says what its page is by modifiers:

            ```swift
            struct NotePage: View {
                @State private var text = ""
                @State private var edited = false

                var body: some View {
                    TextEditor($text)
                        .onTextChanged { _ in edited = true }
                        .pageTitle(edited ? "Note, edited" : "Note")
                        .toolbar {
                            Button("Save") { edited = false }
                                .isEnabled(edited)
                        }
                }
            }
            ```

            | Modifier | Says |
            | --- | --- |
            | `.pageTitle` | the title on the bar, the tab's caption, the window's name |
            | `.pageIcon` | the picture of a tab |
            | `.pageBackground` | what the whole page is made of: a color, a gradient, a blur |
            | `.toolbar`, `.toolbar(.bottom)` | its actions, on the bar at its top or its foot |
            | `.menuBar` | its menus |
            | `.showsNavigationBar(false)`, `.showsTitle(false)` | hides the bar, or the title alone |
            | `.showsBackButton(false)`, `.backButtonTitle` | the way back to it, or from it |
            | `.showsCloseButton(false)` | takes the close button off the bar of a sheet's stack; Escape and a swipe still close the sheet |
            | `.pageTitlePosition(.start)` | the title right after the way back |

            `.toolbar`, `.menuBar`, `.overlays` and `.sheet` may be on any view of the page, beside the state they follow. The
            others are heard from the view the page shows or from its `body`; written further in they say nothing, and the log says so.

            ## Coming and going

            ```swift
            struct Feed: View {
                @State private var posts: [String] = []
                @State private var visits = 0

                var body: some View {
                    VStack { ForEach(posts) { Text($0) } }
                        .onAppearing { visits += 1 }
                        .onCreated {
                            try await Task.sleep(for: .milliseconds(200))
                            posts = ["First", "Second"]
                        }
                }
            }
            ```

            | Handler | Runs |
            | --- | --- |
            | `.onCreated` | once, as the view is made: load what it shows |
            | `.onAppearing`, `.onDisappearing` | each time the page comes into sight or is covered, a tab's too |
            | `.onNavigatedTo`, `.onNavigatedFrom` | once a push or a pop has arrived; once a page pushed over this one covers it |

            ## Where platforms differ

            - Android, GNOME and Windows show the way back as an arrow with no words, so `.backButtonTitle` is not seen there.
            - In a window, a page in no stack and no sidebar view, one in a tab too, has a bar at its top on an iPhone, an iPad and
              Android only while it has an action or a search to show on it. A desktop's window and the Web's show their own bar,
              with the title alone too. A page alone in a sheet has no bar at its top: a stack brings one.
            """#),

        (NavigationStackContract.self, #"""
            ## A path

            A stack shows its root, and over it a page for each value of its path. The path is an array of your own values: append to
            go forward, remove to go back.

            ```swift
            enum Route: Hashable {
                case note(Int)
                case settings
            }

            struct Notes: View {
                @State private var path: [Route] = []

                var body: some View {
                    NavigationStack($path) {
                        VStack {
                            ForEach(1...3) { number in
                                Button("Note \(number)") { path.append(.note(number)) }
                            }
                            Button("Settings") { path.append(.settings) }
                        }
                        .pageTitle("Notes")
                    } destination: { route in
                        switch route {
                        case .note(let number):
                            Button("Back to the start") { path = [] }
                                .pageTitle("Note \(number)")
                        case .settings:
                            Text("Settings").pageTitle("Settings")
                        }
                    }
                }
            }
            ```

            The user's way back - the button, a swipe, a key - shortens the path, so the path always says where the user is.
            `path = [.note(1), .settings]` opens two pages deep at once, as a link into the application does.

            A page that navigates further is given the path as a `@Binding`:

            ```swift
            struct NoteList: View {
                @Binding var path: [Int]

                var body: some View {
                    ItemsView(1...50) { Text("Note \($0)").padding(12) }
                        .onItemActivated { path.append($0) }
                }
            }

            struct Home: View {
                @State private var path: [Int] = []

                var body: some View {
                    NavigationStack($path) {
                        NoteList(path: $path)
                    } destination: { note in
                        Text("Note \(note)")
                    }
                }
            }
            ```

            ## The bar

            Each page says its own title and actions ([Page](Page.md)). The stack says the look of the bar over all of them, and may
            add an action to every page:

            ```swift
            struct Shop: View {
                @State private var path: [Int] = []
                @State private var helped = 0

                var body: some View {
                    NavigationStack($path) {
                        Text("Products").pageTitle("Shop")
                    } destination: { product in
                        Text("Product \(product)").pageTitle("Product \(product)")
                    }
                    .barBackground(.indigo)
                    .barForegroundColor(.white)
                    .toolbar { Button("Help") { helped += 1 } }
                }
            }
            ```

            ## Where it stands

            As a page: what a window shows, a tab, a sidebar view's half, a sheet. Written inside a `VStack` or a page's content it is
            left out, and the log says so. Parts of the application side by side are a [TabView](TabView.md); a list of places beside
            the page a [SidebarView](SidebarView.md).

            ## Where platforms differ

            - A Mac and a browser show the stack's bar as the window's own, one for the window.
            - `.barButtonStyle` and `.barGroupSpacing` are for the Web and inline toolbars: the other platforms keep their own look
              of a bar's buttons.
            - A blur on the bar is Apple's, Windows' and the Web's; Android and GNOME show its color.
            """#),

        (TabViewContract.self, #"""
            ## A page for each tab

            The tabs are your own values, and a closure gives each its page. The page says its tab's words and picture:

            ```swift
            enum Place: CaseIterable { case notes, search }

            struct Main: View {
                @State private var place = Place.notes

                var body: some View {
                    TabView(Place.allCases) { place in
                        switch place {
                        case .notes:
                            Text("Notes").pageTitle("Notes").pageIcon(.home)
                        case .search:
                            Text("Search").pageTitle("Search").pageIcon(.search)
                        }
                    }
                    .selection($place)
                }
            }
            ```

            Writing `place` shows another tab; the user's choice writes it, and `.onSelectionChanged` hears that alone. Each page is
            kept as the user left it.

            ## A stack in each tab

            Give each tab a path of its own, so going forward in one leaves the others where they were:

            ```swift
            struct Mail: View {
                enum Box: CaseIterable { case inbox, sent }

                @State private var inbox: [Int] = []
                @State private var sent: [Int] = []

                var body: some View {
                    TabView(Box.allCases) { box in
                        let path = box == .inbox ? $inbox : $sent
                        NavigationStack(path) {
                            Button("Open the first") { path.wrappedValue.append(1) }
                                .pageTitle(box == .inbox ? "Inbox" : "Sent")
                        } destination: { number in
                            Text("Message \(number)").pageTitle("Message \(number)")
                        }
                        .pageTitle(box == .inbox ? "Inbox" : "Sent")
                        .pageIcon(box == .inbox ? .mail : .share)
                    }
                }
            }
            ```

            Where the tabs stand alone in a window, a tab's page has a bar of its own on an iPhone, an iPad and Android while it has
            an action or a search to show. A desktop's window and the Web's show it on their own bar. Tabs alone in a sheet have no
            bar at the top: put a stack around the tabs, or in the tab.

            ## Tabs that change

            The list may come from a state. A tab is known by its value, not its place: moved, it stays the one shown; when the one
            shown goes, another shows and the selection follows it.

            A bar of tabs that only switches what one page shows is a [Picker](Picker.md) of the kind `.tabBar`.

            ## Where platforms differ

            - A Mac shows the tabs in a row under the window's toolbar, an iPad at the top, a phone at the foot.
            - An iPhone shows up to five tabs. With six or more the first four stand beside the system's More, which lists the
              others.
            """#),

        (SidebarViewContract.self, #"""
            ## Two pages

            A list of places beside the page they open. In a wide window both are side by side; in a narrow one, and on a phone, the
            sidebar slides over the detail.

            ```swift
            struct Folders: View {
                @State private var folder = "Inbox"
                @State private var shown = true
                @State private var overlays = false

                var body: some View {
                    SidebarView {
                        ItemsView(["Inbox", "Archive", "Trash"]) { Text($0).padding(12) }
                            .onItemActivated { name in
                                folder = name
                                if overlays { shown = false }
                            }
                            .pageTitle("Mail")
                    } detail: {
                        Text("Nothing in \(folder)").pageTitle(folder)
                    }
                    .showsSidebar($shown)
                    .sidebarOverlays(into: $overlays)
                }
            }
            ```

            `.sidebarOverlays(into:)` is the platform's word of whether the sidebar lies over the detail now, so a choice closes it on
            a phone and leaves it beside the page on a desktop. Without `.showsSidebar` the platform shows and hides it itself.

            A window that starts with room for both opens the sidebar and writes true into the binding, whatever the state began
            with. An iPad alone starts as the state says.

            ## Further pages

            A stack goes into the detail, and a choice in the sidebar starts it anew:

            ```swift
            struct Library: View {
                @State private var shelf = "Books"
                @State private var path: [Int] = []

                var body: some View {
                    SidebarView {
                        VStack {
                            ForEach(["Books", "Films"]) { name in
                                Button(name) {
                                    shelf = name
                                    path = []
                                }
                            }
                        }
                        .pageTitle("Library")
                    } detail: {
                        NavigationStack($path) {
                            Button("Open the first") { path.append(1) }
                                .pageTitle(shelf)
                        } destination: { number in
                            Text("\(shelf) \(number)").pageTitle("\(shelf) \(number)")
                        }
                    }
                }
            }
            ```

            It is the root of a window or of a sheet, and goes nowhere further in. Its pages name themselves: a title written on the
            `SidebarView` says nothing.

            ## Its bar and its ground

            An item of `.toolbar` is over the detail, or over the sidebar with `.placement(.sidebar)`; `.hidesWithSidebar(true)`
            takes it away with the sidebar. `.showsSidebarToggle(false)` removes the platform's button: the sidebar then shows and
            hides by its state, and by an edge swipe on an iPhone and an iPad, and `.showsSidebarToggle(path.isEmpty)` keeps the
            button to the first page of the detail's stack. `.sidebarBackground` and
            `.sidebarOverlayBackground` say what the sidebar is made of beside the detail and over it.

            Two panels with a divider the user drags, anywhere on a page, are a [SplitView](SplitView.md).

            ## Where platforms differ

            - A Mac hides the sidebar where the window is too narrow for both; it never lies over the detail.
            - Android and GNOME blur nothing: a blur shows its color.
            """#),

        (SheetContract.self, #"""
            ## A page over the window

            A sheet shows while its state is true. The user takes it away too - a swipe, Escape, the way back - and that writes
            false, so the state always tells the truth:

            ```swift
            struct Tasks: View {
                @State private var tasks = ["Milk"]
                @State private var adding = false
                @State private var name = ""

                var body: some View {
                    VStack {
                        ForEach(tasks) { Text($0) }
                        Button("Add a task") { adding = true }
                    }
                    .sheet(isPresented: $adding) {
                        VStack {
                            TextField($name).placeholder("What needs doing?")
                            Button("Add", action: add)
                                .isEnabled(!name.isEmpty)
                        }
                        .spacing(12)
                        .padding(24)
                    }
                }

                private func add() {
                    tasks.append(name)
                    name = ""
                    adding = false
                }
            }
            ```

            ## Showing one of many

            `item:` opens a sheet for a value, and nil takes it away:

            ```swift
            struct Contacts: View {
                @State private var opened: String? = nil

                var body: some View {
                    ItemsView(["Anna", "Jan", "Ola"]) { Text($0).padding(12) }
                        .onItemActivated { opened = $0 }
                        .sheet(item: $opened) { name in
                            Text("All about \(name)").padding(24)
                        }
                }
            }
            ```

            ## Its bars

            The bar at the page's foot, `.toolbar(.bottom)`, shows in any sheet. A bar at the top, with a title, actions and the
            button that closes it, comes with a `NavigationStack` in the sheet:

            ```swift
            struct Settings: View {
                @State private var shown = false
                @State private var path: [String] = []

                var body: some View {
                    Button("Settings") { shown = true }
                        .sheet(isPresented: $shown) {
                            NavigationStack($path) {
                                Button("Account") { path.append("Account") }
                                    .pageTitle("Settings")
                                    .toolbar { Button("Reset") { path = [] } }
                            } destination: { name in
                                Text(name).pageTitle(name)
                            }
                        }
                }
            }
            ```

            `.showsCloseButton(false)` takes the bar's close button away. It locks nothing: Escape, a swipe and the way back still
            close the sheet, so keep a half-finished answer in the state of the view that shows it. The sheet's own `@State` starts
            anew each time it opens.

            ## Its size

            On a wide screen a sheet is as large as its page asks, and at the platform's standard size where the page holds a stack,
            tabs, a list or a web view. On a phone it rises from the bottom.

            A view holds one sheet; two are written on two views. A few words and a yes or no are
            `try await window.confirm("Delete it?")`; something small beside the button that opened it a [Popover](Popover.md).
            """#),

        (PopoverContract.self, #"""
            ## Something small by its button

            A popover shows views beside the one it is written on, while its state is true. A press anywhere else takes it away and
            writes false:

            ```swift
            struct Filters: View {
                @State private var shown = false
                @State private var unreadOnly = false
                @State private var withFiles = false

                var body: some View {
                    Button("Filters") { shown = true }
                        .popover(isPresented: $shown) {
                            VStack {
                                Toggle("Unread only", isOn: $unreadOnly)
                                Toggle("With files", isOn: $withFiles)
                            }
                            .spacing(12)
                            .padding(16)
                        }
                }
            }
            ```

            Its content sizes it. For one of several explanations hand it a value: nil hides it, another value changes what it shows.

            ```swift
            struct Terms: View {
                @State private var explained: String? = nil

                var body: some View {
                    HStack {
                        Button("Sync") { explained = "Keeps your mail the same everywhere." }
                        Button("Backup") { explained = "Saves a copy every night." }
                    }
                    .spacing(8)
                    .popover(item: $explained) { Text($0).padding(16) }
                }
            }
            ```

            Keep the view a popover stands by shown while the popover is: `.isVisible(isEditing || shown)` for a button that shows
            only while something else has the keyboard, which the popover may take.

            A list of commands is a [Menu](ButtonMenu.md), a word as the pointer rests `.tooltip("…")`, and a whole page a
            [Sheet](Sheet.md).

            ## Where platforms differ

            - On the Web a popover is away while the view it stands by is hidden, and comes back with it.
            """#),
    ]
}
