// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI

extension ControlDictionary {
    /// The guides of what pages, their bars, their windows and what is over them share.
    /// Design: docs/design/contracts/dictionary.md#guides
    static let tierPageGuides: [Guide] = [
        (PageElementContract.self, #"""
            ## A page and its name

            Set a page's title, icon and background on its outermost view. When a tab contains a
            [NavigationStack](../NavigationStack.md), set the tab's title and icon on the stack.
            The page inside the stack can have its own title.

            ```swift
            enum Section: CaseIterable { case notes, settings }

            struct Main: View {
                @State private var section = Section.notes
                @State private var path: [Int] = []

                var body: some View {
                    TabView(Section.allCases) { section in
                        switch section {
                        case .notes:
                            NavigationStack($path) {
                                Button("Open note 1") { path.append(1) }
                                    .pageTitle("All notes")
                            } destination: { note in
                                Text("Words of note \(note)").pageTitle("Note \(note)")
                            }
                            .pageTitle("Notes")
                            .pageIcon(.edit)
                        case .settings:
                            Text("Settings")
                                .pageTitle("Settings")
                                .pageIcon(.settings)
                        }
                    }
                    .selection($section)
                    .pageBackground(Color(light: .white, dark: .black))
                }
            }
            ```

            | Modifier | On a page | On a stack or tab view |
            | --- | --- | --- |
            | `.pageTitle` | Title of the bar, tab or window | Title of the enclosing tab |
            | `.pageIcon` | Tab icon | Icon of the enclosing tab |
            | `.pageBackground` | Background of the entire page, including its bars | Default background for pages without their own |

            ## What goes wrong

            | You see | Because |
            | --- | --- |
            | a tab with no words or picture | the stack in it says none: the titles of its pages are for its bar |
            | no title on a phone | a title alone does not create a [top bar](../Page.md#where-platforms-differ). Use a `NavigationStack` to show one |
            | nothing at all, and `says something of a page, written on a view no page shows` in the log | it is written on a view inside the page: write it on the outermost |
            | a strip of another color round the content | `.background` on the content, where `.pageBackground` was meant |

            Use `.pageTitle($title)` to update a title directly or `.pageTitle("Editing \(title)")` to build a string
            when `title` changes. See [Page](../Page.md) for the other modifiers and
            [page titles](../../interface/navigation-and-presentation.md#what-a-view-says-of-its-page) for where each title appears.
            """#),

        (BarElementContract.self, #"""
            ## The look of a bar

            Add [toolbar actions](../Toolbar.md) to each page. Set the bar's appearance once on the navigation stack,
            tab view or sidebar view that contains those pages.

            ```swift
            struct Shop: View {
                @State private var path: [Int] = []
                @State private var color = Color.indigo

                var body: some View {
                    NavigationStack($path) {
                        VStack {
                            Button("Open product 1") { path.append(1) }
                            Button("A warmer bar") { color = .tomato }
                        }
                        .spacing(8)
                        .pageTitle("Shop")
                    } destination: { product in
                        Text("Product \(product)").pageTitle("Product \(product)")
                    }
                    .barBackground($color)
                    .barForegroundColor(.white)
                }
            }
            ```

            | Modifier | Controls | Default |
            | --- | --- | --- |
            | `.barBackground` | a color, a gradient, a blur or glass | the platform's own material |
            | `.barForegroundColor` | the title, the way back and the actions | the platform's color; on a dark ground of yours, light |
            | `.barItemLook` | `.plain`, `.rounded` or `.glass`, of all its items at once: buttons, toggles, menus, a search field | the platform's look. On the Web `.plain`, but on a touch screen glass at a page's foot and in a `Toolbar` |
            | `.barGroupSpacing` | the room between groups of items | the platform's |

            The default material follows the system theme. If you choose a background, check that the foreground
            stays legible in both light and dark themes.

            `.barBackground` and `.barForegroundColor` apply to the top bar. `.barItemLook` and `.barGroupSpacing`
            apply to both bars unless you specify [an edge with `at:`](BottomBarElement.md).

            These modifiers do not compile on an ordinary page view. The nearest enclosing
            [stack, tabs or sidebar](../../interface/toolbars-and-menus.md#the-bars-look) that sets a value supplies it.
            An inline [Toolbar](../Toolbar.md) also accepts all four modifiers or a `Style<Toolbar>`.

            ## Where platforms differ

            | Modifier | Platform support |
            | --- | --- |
            | `.barBackground` | All platforms support color. iPhone and iPad support blur and glass. Windows and the Web use blur for glass. Mac, Android and GNOME use the material's fallback color. |
            | `.barForegroundColor` | iPhone, iPad, Windows, GNOME and the Web apply the color throughout. A Mac uses it for the title. Android uses it to choose light or dark action text. |
            | `.barItemLook` | The Web supports all looks. An inline `Toolbar` supports all looks on Mac and offers `.plain` and `.glass` on iPhone and iPad. |
            | `.barGroupSpacing` | Web only. |
            """#),

        (BottomBarElementContract.self, #"""
            ## Styling the bottom bar

            Add actions with `.toolbar(.bottom)`. On the Web, use `at: .bottom` to give them a different
            [appearance](BarElement.md) from the actions at the top.

            ```swift
            @State var path: [Int] = []

            NavigationStack($path) {
                Text("Choose a file")
                    .toolbar { Button("Open first") { path.append(1) } }
                    .toolbar(.bottom) { Button("Open last") { path.append(10) } }
            } destination: { file in
                Text("File \(file)")
            }
            .barItemLook(.plain)
            .barItemLook(.glass, at: .bottom)
            ```

            | You want | Write |
            | --- | --- |
            | both bars alike | `.barItemLook(.plain)` |
            | glass on the bottom bar | `.barItemLook(.glass, at: .bottom)` after it |
            | the top alone | `.barItemLook(.glass, at: .top)` |
            | more space between groups at the bottom | `.barGroupSpacing(16, at: .bottom)` |

            The last modifier for each bar wins. Set the shared look first, then override one edge.
            Nested stacks, tabs and sidebars inherit the settings they leave unspecified.

            An inline `Toolbar` is a single bar. Omit `at:` there or the code will not compile.

            ## Where platforms differ

            On the Web, **Open first** looks plain and **Open last** uses glass. The other platforms use
            their own appearance and spacing for both bars.
            """#),

        (OpenedLinkElementContract.self, #"""
            ## A link into the application

            An address of the application's own, `notes://note/7`, opens it from a mail or a browser. `.onLinkOpened` hears it
            on the page, or on the stack that should go somewhere:

            ```swift
            struct Notes: View {
                @State private var path: [Int] = []

                var body: some View {
                    NavigationStack($path) {
                        Text("Notes").pageTitle("Notes")
                    } destination: { note in
                        Text("Note \(note)").pageTitle("Note \(note)")
                    }
                    .onLinkOpened(follow)
                }

                private func follow(_ address: String) {
                    guard let number = address.split(separator: "/").last.flatMap({ Int($0) }) else { return }
                    path = [number]
                }
            }
            ```

            An address comes from outside: read it as you read what a user types, and leave alone what you do not know.

            Nothing is heard until the platform knows the scheme is yours. Each has its own file for it, listed with which
            window a link goes to in [links into the
            application](../../interface/application-and-sessions.md#links-into-the-application). A link that goes out is a
            [Link](../Link.md).
            """#),

        (WindowCloseElementContract.self, #"""
            ## May this window close?

            `.onWindowCloseRequested` is asked before the window closes, by the user or by the program. Answer true to close it
            and false to keep it with everything in it:

            ```swift
            struct Draft: View {
                @Environment(\.window) private var window
                @State private var text = ""
                @State private var saved = ""

                var body: some View {
                    TextEditor($text)
                        .toolbar { Button("Save") { saved = text } }
                        .onWindowCloseRequested(mayClose)
                }

                private func mayClose() async throws -> Bool {
                    guard text != saved else { return true }
                    return try await window.confirm("Discard the changes?", accept: "Discard", cancel: "Keep editing")
                }
            }
            ```

            The likely mistake is to close the window from inside: that call is refused, and answering true is what closes it. A
            handler that throws keeps the window. It is said of the page the user sees; for what must be asked whichever page
            shows, write it on the stack or the tabs around them.

            `window.close()` throws `WindowError.closeRefused` where a page said no. [Asking before a window
            closes](../../interface/application-and-sessions.md#asking-before-a-window-closes) has who is asked first and how a
            test asks.

            ## Where platforms differ

            - An iPad's window swiped away, a browser's tab, an Android task removed and an application quitting ask nobody.
              Keep what must survive them as it changes.
            """#),

        (PresentedElementContract.self, #"""
            ## Over the page

            A [Sheet](../Sheet.md) is a page over the window and a [Popover](../Popover.md) something small beside a button.
            Both are shown by a state, and both write it back when the user takes them away:

            ```swift
            struct Library: View {
                @State private var adding = false
                @State private var explaining = false
                @State private var books = ["Emma"]

                var body: some View {
                    VStack {
                        ForEach(0..<books.count) { Text(books[$0]) }
                        Button("Add a book") { adding = true }
                            .sheet(isPresented: $adding) {
                                Button("Add Persuasion", action: add).padding(24)
                            }
                        Button("What is this?") { explaining = true }
                            .popover(isPresented: $explaining) {
                                Text("The books you own.").padding(16)
                            }
                    }
                    .spacing(8)
                }

                private func add() {
                    books.append("Persuasion")
                    adding = false
                }
            }
            ```

            So the state always says whether it is there: a swipe, Escape or a tap beside it writes false. There is no function
            that shows or closes one. To show one of several things hand a value, `.sheet(item: $opened) { book in … }`: nil
            takes it away. Its own `@State` starts anew each time.

            A question with two answers is `window.confirm` ([dialogs](../../interface/asking-the-platform.md#dialogs)).
            """#),

        (SessionElementContract.self, #"""
            ## In use, in sight, or neither

            A window and a scene say how the user sees them as a phase, which a view reads from the environment. There is no
            handler to write on the window: follow the state.

            ```swift
            struct Clock: View {
                @Environment(\.window) private var window
                @State private var note = ""
                @State private var saved = ""

                var body: some View {
                    VStack {
                        TextField($note).placeholder("A note")
                        Text(window.phase == .active ? "In use" : "Behind another window")
                        Text("Kept: \(saved)")
                    }
                    .spacing(8)
                    .onChanged(window.phase) { _, phase in
                        if phase == .background { saved = note }
                    }
                }
            }
            ```

            | Phase | The window is |
            | --- | --- |
            | `.active` | in use |
            | `.inactive` | in sight, with another in front |
            | `.background` | minimized, hidden, not made yet or going away |

            Save as it goes to the background: nothing promises that it comes back. `\.scene` and `\.application` have a phase
            each, and [phases](../../interface/application-and-sessions.md#phases) says how the three follow one another. A page
            covered by another page is no phase: it hears `.onDisappearing` ([Page](../Page.md)).

            ## Where platforms differ

            - On GNOME a minimized window is not told that it is, so its phase stays as it was.
            """#),
    ]
}
