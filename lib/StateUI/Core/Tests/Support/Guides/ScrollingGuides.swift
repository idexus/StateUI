// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI

extension ControlDictionary {
    /// The guides of what scrolls, and what is at its edges and over it.
    /// Design: docs/design/contracts/dictionary.md#guides
    static let scrollingGuides: [Guide] = [
        (ScrollViewContract.self, #"""
            ## Content longer than its room

            A scroller shows a part of its content and lets the user move the rest into sight. Put a stack in it:

            ```swift
            ScrollView {
                VStack {
                    ForEach(1...40) { Text("Line \($0)") }
                }
                .spacing(8)
                .padding(16)
            }
            ```

            It needs less room than its content: a page, a `.fill` row of a [Grid](Grid.md), a `.height`. In a `VStack` it is as
            tall as its content, so nothing scrolls. `.orientations(.horizontal)` scrolls across, `.all` each way, and
            `.scrollIndicator(vertical: .never)` hides the bar.

            It builds all of its content at once. More than a few screens of rows belong in an [ItemsView](ItemsView.md).

            ## Where it stands

            `.scrollOffset($offset)` goes both ways: writing it moves the content, the user's scrolling writes it.

            ```swift
            struct Terms: View {
                @State private var offset = Point.zero

                var body: some View {
                    Grid {
                        ScrollView {
                            VStack { ForEach(1...80) { Text("Paragraph \($0)") } }
                        }
                        .scrollOffset($offset)
                        Button("To the top") { offset = .zero }
                            .gridRow(1)
                    }
                    .rows(.fill, .automatic)
                }
            }
            ```

            To follow it frame by frame - a header that shrinks - read where it is: `.samples(\.scrollOffset) { … }`.
            `.onScrollStopped` runs once a movement of the user's has ended, never after the application's own write: the moment to
            snap to a page of yours:

            ```swift
            struct CardStrip: View {
                @State private var offset = Point.zero
                @State private var stands = Point.zero

                var body: some View {
                    ScrollView {
                        HStack {
                            ForEach(1...6) { card in Text("Card \(card)").width(320) }
                        }
                    }
                    .orientations(.horizontal)
                    .scrollOffset($offset)
                    .samples(\.scrollOffset, into: $stands)
                    .onScrollStopped {
                        offset = Point(x: (stands.x / 320).rounded() * 320, y: 0)
                    }
                }
            }
            ```

            ## Around it

            - A header, or a field at the foot that rises with the keyboard, is an [inset](SafeAreaInset.md); `.ignoresSafeArea(.all)`
              lets the rows run under it and under the page's bars.
            - `.onRefreshRequested` offers the pull that refreshes, on a phone, a tablet and Windows
              ([RefreshElement](tiers/RefreshElement.md)).

            ```swift
            struct News: View {
                @State private var items = ["Morning"]
                @State private var refreshing = false

                var body: some View {
                    ScrollView {
                        VStack { ForEach(items) { Text($0) } }
                    }
                    .isRefreshing($refreshing)
                    .onRefreshRequested(policy: .ignoreWhileRunning) {
                        defer { refreshing = false }
                        try await Task.sleep(for: .seconds(1))
                        items.insert("News \(items.count + 1)", at: 0)
                    }
                }
            }
            ```

            A scroller inside another in the same direction fights it for the hand; across it, a row of cards in a page, is fine.

            ## Where platforms differ

            - A Mac, GNOME and a browser have no pull to refresh: offer a button or a menu item there.
            """#),

        (ItemsViewContract.self, #"""
            ## Rows of data

            A list shows any number of items and builds only those near the screen. Its items are your own values; each is known by
            itself, or by the key you name:

            ```swift
            struct Contact: Hashable {
                let id: Int
                var name: String
            }

            let contacts = (1...500).map { Contact(id: $0, name: "Person \($0)") }

            ItemsView(contacts, id: \.id) { contact in
                HStack {
                    Image(.person)
                    Text(contact.name)
                }
                .spacing(12)
                .padding(horizontal: 14, vertical: 10)
            }
            ```

            A list has no height of its own: give it a page, a `.fill` row of a [Grid](Grid.md) or a `.height`. One across a row needs a
            width. A list with items and no room for them is not seen, and the log says `EMPTY_VIEWPORT` with its size and why.

            ## What an item is

            An item is known by its value, or by the key you named, and not by the words it shows. The key stays the same while it is
            the same item, and may be once in the whole list, whatever section it is in. An item moved to another section is still
            that item. Where one thing shows twice - a favorite, and again among all the contacts - give each row a key of its own,
            made of the section's and the thing's. A repeated key reports `REPEATED_IDENTITY`. It cannot be selected or
            activated, and `scroll(to:)` throws `StateUIError.ambiguousItem` before sending a request.

            Each item is a view of its own. A state read in the row is the row's to follow, so a write builds the rows that read it
            and never the list:

            ```swift
            struct Chore: Hashable {
                let id: Int
                let name: String
            }

            struct ChoreRow: View {
                let chore: Chore
                @Binding var done: Set<Int>

                var body: some View {
                    HStack {
                        Text(chore.name)
                        Spacer()
                        Button(done.contains(chore.id) ? "Done" : "Finish", action: finish)
                    }
                    .padding(horizontal: 14, vertical: 8)
                }

                private func finish() {
                    done.insert(chore.id)
                }
            }

            struct Chores: View {
                private let chores = (1...200).map { Chore(id: $0, name: "Chore \($0)") }
                @State private var done: Set<Int> = []

                var body: some View {
                    ItemsView(chores, id: \.id) { chore in
                        ChoreRow(chore: chore, done: $done)
                    }
                }
            }
            ```

            What a row must remember belongs in the list's own state, as `done` does. A `@State` in the row lives only while the row
            is near the screen, and starts anew when the user scrolls back to it.

            ## Down, across, in columns

            ```swift
            enum Shape: CaseIterable { case list, row, grid }

            @State var shape = Shape.list

            Grid {
                Picker(Shape.allCases, selection: $shape).kind(.segmented)
                ItemsView(1...200) { Text("Item \($0)").padding(10) }
                    .layout(shape == .list ? .list(spacing: 4)
                        : shape == .row ? .row(spacing: 8)
                        : .grid(minimumItemWidth: 120, spacing: 8))
                    .gridRow(1)
            }
            .rows(.automatic, .fill)
            ```

            ## Selecting, and opening

            The state says how many the user may select: an optional for one, a `Set` for many. Selecting and opening are two things;
            a tap on a phone and a click on a desktop open an item, heard by `.onItemActivated`:

            ```swift
            struct Mail: View {
                @State private var selected: Int? = nil
                @State private var opened = "Nothing open"

                var body: some View {
                    Grid {
                        ItemsView(1...100) { Text("Message \($0)").padding(12) }
                            .selection($selected)
                            .onItemActivated { id in opened = "Message \(id)" }
                        Text(opened).gridRow(1)
                    }
                    .rows(.fill, .automatic)
                }
            }
            ```

            With `@State var chosen: Set<Int> = []` the same `.selection($chosen)` selects many, and a click opens nothing. The
            selection is a value of yours: writing it selects, and `.onSelectionChanged` hears the user alone.

            **A search hides rows, not the selection.** An item that a filter takes off the list stays in your `Set`, and the
            next selection the user makes writes the set anew with the items on the list alone. Decide which you mean: clear
            the selection as the search changes, or keep what is hidden apart and put it back,
            `kept = chosen.subtracting(shown)`.

            An item's `.contextMenu { }` is its actions, offered as swipe actions too on an iPhone and an iPad.

            ## Sections, a header, nothing to show

            ```swift
            struct Phonebook: View {
                let groups = ["A": ["Adam", "Anna"], "B": ["Beata"]]

                var body: some View {
                    ItemsView(sections: groups.keys.sorted().map { letter in
                        ItemsSection(groups[letter] ?? []) { Text($0).padding(10) }
                            .id(letter)
                            .header { Text(letter).font(.headline).padding(10) }
                    })
                    .emptyView { Text("No contacts yet") }
                }
            }
            ```

            `.header` and `.footer` on the list come before and after everything.

            ## More as the user nears the end

            ```swift
            struct Feed: View {
                @State private var count = 40

                var body: some View {
                    ItemsView(0..<count) { Text("Post \($0)").padding(12) }
                        .onEndReached(within: 5, policy: .ignoreWhileRunning) {
                            try await Task.sleep(for: .milliseconds(400))
                            count += 40
                        }
                }
            }
            ```

            It is told once each time the user comes within so many items of the end, and again once they have scrolled away or items
            have come or gone. Two such handlers on one list are both heard at the farthest distance either names.

            ## Which items are in sight

            `.onVisibleItemsChanged` hands you the keys of the items on the screen, in their order. Headers, footers and rows made
            ready past the edge are not among them. When items are added before those being read, as older messages are,
            `.preservesScrollPosition(true)` keeps the first one in sight where it stood:

            ```swift
            struct History: View {
                @State private var first = 100
                @State private var visible: [Int] = []

                var body: some View {
                    Grid {
                        Button("Earlier messages") { first -= 50 }
                        ItemsView(first..<200) { Text("Message \($0)").padding(12) }
                            .onVisibleItemsChanged { visible = $0 }
                            .preservesScrollPosition(true)
                            .gridRow(1)
                        Text("Messages \(visible.first ?? 0) to \(visible.last ?? 0)")
                            .gridRow(2)
                    }
                    .rows(.automatic, .fill, .automatic)
                }
            }
            ```

            It is off unless said. If that item is the one that went, the next one that stayed takes its place. A scroll you ask for,
            below, goes before it. Try it on each platform you ship where rows change their height.

            ## Going to an item

            The list's handle goes to an item by its own key, in sight or not:

            ```swift
            struct Log: View {
                @State private var list = Control<ItemsView<Int>>()

                var body: some View {
                    Grid {
                        ItemsView(1...1_000) { Text("Line \($0)") }
                            .control(list)
                        Button("Line 500", policy: .cancelPrevious, action: goToLine500)
                            .gridRow(1)
                    }
                    .rows(.fill, .automatic)
                }

                private func goToLine500() async throws {
                    try await list.scroll(to: 500, alignment: .start)
                }
            }
            ```

            `.isRefreshing` and `.onRefreshRequested` offer the pull that refreshes ([RefreshElement](tiers/RefreshElement.md)).

            ## Where platforms differ

            - The pull to refresh is a phone's and a tablet's. A Mac, Windows, GNOME and a browser have none on a list: offer a button.
            - On an iPad's and a desktop's keyboard, while the list has it, Return opens the selected item of a list selecting
              one, in a grid and a row too. The up and down arrows move that selection in a list laid out in one column; in a
              grid the platform's own arrows move about. A list selecting several opens nothing by a key.
            - Beside a window's main button, `.role(.primary)`, a Mac gives Return to the button, the others to the list.
            """#),

        (SafeAreaInsetContract.self, #"""
            ## A view along an edge

            An inset puts a view along an edge of another, and the content keeps clear of it. The one everybody needs is a field at
            a page's foot, over the keyboard:

            ```swift
            struct Chat: View {
                @State private var messages = ["Hello"]
                @State private var draft = ""

                var body: some View {
                    ScrollView {
                        VStack { ForEach(0..<messages.count) { Text(messages[$0]) } }
                            .spacing(8)
                            .padding(12)
                    }
                    .ignoresSafeArea(.all)
                    .safeAreaInset(edge: .bottom) {
                        HStack {
                            TextEditor($draft).growsWithText(true)
                            Button("Send") {
                                messages.append(draft)
                                draft = ""
                            }
                        }
                        .spacing(8)
                        .padding(12)
                    }
                }
            }
            ```

            `.ignoresSafeArea(.all)` on the scroller lets its rows run under the inset and under the page's bars; the first and the
            last still stop clear. Without it the content ends at the inset. A scroller at its end stays there as the inset grows.

            ## Several, and beside

            The last one written is the outermost. `.start` and `.end` follow the reading direction:

            ```swift
            ScrollView {
                VStack { ForEach(1...40) { Text("Line \($0)") } }
            }
            .ignoresSafeArea(.top)
            .safeAreaInset(edge: .start) {
                Text("Outline").width(120)
            }
            .safeAreaInset(edge: .top) {
                Text("Chapter one").padding(12)
            }
            ```

            `spacing: 8` leaves a gap between the inset and the content. Tab and a screen reader meet an inset where
            it stands: one along the top or the start before the content, one along the foot or the end after it.

            | Written on | It is |
            | --- | --- |
            | a page's content | within the page's bars, over the keyboard at the foot |
            | a view inside a page | along that view's own edge |
            | a `NavigationStack`, a `TabView`, a `SidebarView` | around its pages, staying as they change, so a field in it keeps the keyboard through a push |

            How rows look as they pass under it is a word of [ScrollEdge](ScrollEdge.md). A bar of buttons at the foot is
            `.toolbar(.bottom)` ([Toolbar](Toolbar.md)).
            """#),

        (ScrollEdgeContract.self, #"""
            ## Rows under a bar

            `.scrollEdge` says how rows show where they pass under a bar or an [inset](SafeAreaInset.md):

            | Word | The rows |
            | --- | --- |
            | `.automatic`, unless said | end as the platform's own do: softly, or at a line |
            | `.hard` | are cut at the edge, along a line |
            | `.none` | show through as they are |

            ```swift
            ScrollView {
                VStack { ForEach(1...60) { Text("Row \($0)") } }
            }
            .ignoresSafeArea(.all)
            .safeAreaInset(edge: .top) {
                Text("Today").font(.headline).padding(12)
            }
            .scrollEdge(.hard, at: .top)
            ```

            Written on a `NavigationStack` it is every page's, on a page's content that page's own. It may come from a state,
            `.scrollEdge($edge)`. Nothing is drawn while nothing passes under, so a header needs no ground of its own.

            ## Where platforms differ

            - A Mac keeps its own edge under a sidebar's bar, and GNOME's flat bars show their shadow whatever is asked.
            - On Windows, a page's bottom toolbar uses the same acrylic as a bottom inset for `.automatic`
              and `.hard` while more content remains below. Each pane follows its own scroll position.
            """#),

        (OverlayContract.self, #"""
            ## Over every page

            `.overlays` lays views over the window, above whichever page shows: a notice, a player. A click beside them goes through
            to the page:

            ```swift
            struct Library: View {
                @State private var offline = false
                @State private var path: [Int] = []

                var body: some View {
                    NavigationStack($path) {
                        Toggle("Offline", isOn: $offline)
                    } destination: { number in
                        Text("Page \(number)")
                    }
                    .overlays {
                        if offline {
                            HStack { Text("Working offline") }
                                .padding(horizontal: 14, vertical: 8)
                                .background(.gold)
                                .shape(.capsule)
                                .alignment(horizontal: .center, vertical: .top)
                                .margin(12)
                        }
                    }
                }
            }
            ```

            | Declared on | It is over |
            | --- | --- |
            | the window's page, or an arrangement there | every page, under the window's sheets |
            | a page of a stack | that page, while it is shown |
            | a sheet's page | that sheet |

            Something over one part of a page is a [ZStack](ZStack.md); a question that waits for an answer `window.alert` or
            `window.confirm`; a page over the window a [Sheet](Sheet.md).
            """#),
    ]
}
