// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI

extension ControlDictionary {
    /// The guides of what pages, their bars, their windows and what is over them share.
    /// Design: docs/design/contracts/dictionary.md#guides
    static let tierPageGuides: [Guide] = [
        (PageElementContract.self, #"""
            ## A page and its name

            A page says a title, a picture and a ground of its own, by modifiers on the view it shows. A
            [NavigationStack](../NavigationStack.md) or a [TabView](../TabView.md) that is in a tab says a title and a
            picture too, for that tab:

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

            | Written | On a page it is | On an arrangement it is |
            | --- | --- | --- |
            | `.pageTitle` | the bar's title, a tab's words, the window's name | the words of the tab it is in |
            | `.pageIcon` | a tab's picture | the picture of the tab it is in |
            | `.pageBackground` | what the whole page is made of, bars included | the ground of each of its pages that says none |

            ## What goes wrong

            | You see | Because |
            | --- | --- |
            | a tab with no words or picture | the stack in it says none: the titles of its pages are for its bar |
            | no title on a phone | the page is in no stack, so it has no bar to show one on |
            | nothing at all, and `says something of a page, written on a view no page shows` in the log | it is written on a view inside the page: write it on the outermost |
            | a strip of another color round the content | `.background` on the content, where `.pageBackground` was meant |

            The words follow a state, by the body that reads it or as `.pageTitle($title)`. [Page](../Page.md) lists everything
            else a page says, and [what a view says of its
            page](../../interface/navigation-and-presentation.md#what-a-view-says-of-its-page) who is heard and what names what.
            """#),

        (BarElementContract.self, #"""
            ## The look of a bar

            What goes on a bar, each page says ([Toolbar](../Toolbar.md)). How the bar looks is said once, on what holds the
            pages - a stack, tabs, a sidebar view - so it is the same on all of them:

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

            | Modifier | Says | Unless said |
            | --- | --- | --- |
            | `.barBackground` | a color, a gradient, a blur or glass | the platform's own material |
            | `.barForegroundColor` | the title, the way back and the actions | the platform's color; on a dark ground of yours, light |
            | `.barItemLook` | `.plain`, `.rounded` or `.glass`, of all its items at once: buttons, toggles, menus, a search field | the platform's look. On the Web `.plain`, but on a touch screen glass at a page's foot and in a `Toolbar` |
            | `.barGroupSpacing` | the room between groups of items | the platform's |

            Leave them all unsaid unless the bar carries a brand: the platform's own material follows its theme and its next
            look. A color of yours stays the same in the light theme and the dark one, so choose a `.barForegroundColor` with it, or
            give both a dark half.

            A page has a bar at its foot too, `.toolbar(.bottom)`. `.barItemLook` and `.barGroupSpacing` are said of both, and
            `at:` says one ([BottomBarElement](BottomBarElement.md)); the background and the color are the top bar's.

            Written on a page's content it does not compile: a page has no bar's look of its own. The nearest arrangement around
            the page that says a value gives it ([the bar's look](../../interface/toolbars-and-menus.md#the-bars-look)). A
            [Toolbar](../Toolbar.md) among views takes the same four, or a `Style<Toolbar>`.

            ## Where platforms differ

            | Modifier | Is followed |
            | --- | --- |
            | `.barBackground` | everywhere as a color. A blur is Windows', the iPhone's, the iPad's and the Web's, glass the iPhone's and the iPad's; others show a color for it |
            | `.barForegroundColor` | whole on an iPhone, an iPad, Windows, GNOME and the Web. On a Mac by the title alone, and on Android the words of the actions are dark or light by it |
            | `.barItemLook` | all looks on the Web and on a Mac's `Toolbar` in content. On iPhone and iPad a `Toolbar` offers `.plain` and `.glass` |
            | `.barGroupSpacing` | on the Web |
            """#),

        (BottomBarElementContract.self, #"""
            ## One bar of the two

            A page has a bar at its top and, with `.toolbar(.bottom)`, one at its foot. A [bar's look](BarElement.md) is said of
            both, and `at:` says it of one:

            ```swift
            struct Files: View {
                @State private var path: [Int] = []

                var body: some View {
                    NavigationStack($path) {
                        Button("Open file 1") { path.append(1) }
                            .pageTitle("Files")
                            .toolbar { Button("Share") {} }
                            .toolbar(.bottom) { Button("Print") {} }
                    } destination: { file in
                        Text("File \(file)").pageTitle("File \(file)")
                    }
                    .barItemLook(.plain)
                    .barItemLook(.glass, at: .bottom)
                }
            }
            ```

            | You want | Write |
            | --- | --- |
            | both bars alike | `.barItemLook(.plain)` |
            | the foot apart | `.barItemLook(.glass, at: .bottom)` after it |
            | the top alone | `.barItemLook(.glass, at: .top)` |
            | the groups at the foot further apart | `.barGroupSpacing(16, at: .bottom)` |

            Of two words said of one bar the later stands, so write the one with no edge first: after it, it is both bars' again.
            Another arrangement inside this one says each bar's anew, and a bar it says nothing of keeps this one's.

            A `Toolbar` among views is one bar: `at:` does not compile there.

            ## Where platforms differ

            The Web follows it. The other platforms' bars keep their own look and room, at the top and at the foot.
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
                        ForEach(books) { Text($0) }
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
