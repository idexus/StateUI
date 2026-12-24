# Navigation and presentation

Where the user is, is a state of yours: a path, a chosen tab, a sheet shown or
not. Going somewhere is writing it, and the user's own way back writes it too,
so there is no navigation command and no router to keep in step.

| The user | Write |
| --- | --- |
| goes deeper and comes back | [`NavigationStack`](../controls/NavigationStack.md) |
| switches between a few equal parts of the application | [`TabView`](../controls/TabView.md) |
| picks from a list of places beside the page | [`SidebarView`](../controls/SidebarView.md) |
| does a side task over the page, then returns to it | [`.sheet`](../controls/Sheet.md) |
| sets something small beside the button that opened it | [`.popover`](../controls/Popover.md) |
| must see a notice whichever page shows | [`.overlays`](../controls/Overlay.md) |
| answers one question | [`window.confirm`, `alert`, `prompt`, `chooseAction`](asking-the-platform.md#dialogs) |
| works in two places side by side on a desktop | [a window](application-and-sessions.md#opening-and-closing) |
| follows a link into the application | [`.onLinkOpened`](application-and-sessions.md#links-into-the-application) |

Each element's page says how it is written. This chapter says how they work
together. What is on their bars is in
[Toolbars and menus](toolbars-and-menus.md).

## What stands in what

A `NavigationStack`, a `TabView` and a `SidebarView` arrange pages, and go
where a page goes:

```text
window or sheet
└── SidebarView                 only here, at the root
    ├── sidebar: a page
    └── detail:  a page, a TabView or a NavigationStack
                          └── a tab: a page or a NavigationStack
                                         └── the root and every destination: a page
```

| Place | Takes |
| --- | --- |
| what a window or a sheet shows | a page, a stack, tabs, a sidebar view |
| either half of a sidebar view | a page, a stack, tabs |
| a tab, a stack's root, a stack's destination | a page, a stack, tabs |
| a `VStack` or any other layout, a page's content | none of the three |

- An arrangement may be the whole `body` of your own view, as in the example
  below. Written further in, it is left out, and the log says so:
  `NavigationStack stands where a page stands … and was left out of Stack`.
- A place shows one page. An `if`/`else` or a `switch` there chooses between
  pages, and each choice is a page made anew: what it held in its own `@State`
  is gone when the user comes back to it. Keep that in the view around it.
- An `if` with no `else` does not compile there, since a place always shows a
  page.
- Two panels with a divider between them, inside a page, are a
  [`SplitView`](../controls/SplitView.md).

## One application, whole

Folders in a sidebar, a folder's notes in a stack beside it, and a sheet for a
new note:

```swift
enum Folder: String, CaseIterable {
    case personal = "Personal", work = "Work"
}

struct Note: Hashable {
    let id: Int
    let title: String
    let folder: Folder
}

struct NewNote: View {
    let folder: Folder
    @Binding var notes: [Note]
    @Binding var shown: Bool
    @State private var title = ""

    var body: some View {
        VStack {
            TextField($title).placeholder("Title")
            Button("Add", action: add)
                .isEnabled(!title.isEmpty)
        }
        .spacing(12)
        .padding(24)
    }

    private func add() {
        let id = (notes.map(\.id).max() ?? 0) + 1
        notes.append(Note(id: id, title: title, folder: folder))
        shown = false
    }
}

struct NoteList: View {
    let folder: Folder
    @Binding var notes: [Note]
    @Binding var path: [Note]
    @State private var adding = false

    var body: some View {
        ItemsView(notes.filter { $0.folder == folder }, id: \.id) { note in
            Text(note.title).padding(12)
        }
        .onItemActivated { id in
            if let note = notes.first(where: { $0.id == id }) { path.append(note) }
        }
        .pageTitle(folder.rawValue)
        .toolbar {
            Button("New note") { adding = true }
        }
        .sheet(isPresented: $adding) {
            NewNote(folder: folder, notes: $notes, shown: $adding)
        }
    }
}

struct NotesPage: View {
    @State private var notes = [
        Note(id: 1, title: "Groceries", folder: .personal),
        Note(id: 2, title: "Agenda", folder: .work),
    ]
    @State private var folder = Folder.personal
    @State private var path: [Note] = []
    @State private var showsFolders = true
    @State private var foldersOverlay = false

    var body: some View {
        SidebarView {
            VStack {
                ForEach(Folder.allCases) { each in
                    Button(each.rawValue) { choose(each) }
                }
            }
            .spacing(8)
            .padding(16)
            .pageTitle("Notes")
        } detail: {
            NavigationStack($path) {
                NoteList(folder: folder, notes: $notes, path: $path)
            } destination: { note in
                Text(note.title).pageTitle(note.title)
            }
        }
        .showsSidebar($showsFolders)
        .sidebarOverlays(into: $foldersOverlay)
    }

    private func choose(_ chosen: Folder) {
        folder = chosen
        path = []
        if foldersOverlay { showsFolders = false }
    }
}
```

- **Each state is kept where everybody who writes it can reach it.** The folder,
  the path and the notes belong to `NotesPage`. A page that moves the user is
  lent the path as a `@Binding`; `adding` is the list's own.
- **A choice in the sidebar empties the path.** Otherwise the detail would go on
  showing a note of the folder left.
- **The sidebar closes itself only where it lies over the page,** on a phone and
  in a narrow window.
- **Each page says its own title and its own actions.** The sheet's page says
  none, as a sheet has a bar at its top only with a stack in it.

To see that it works, open the note, go back and read the page in a test
window, as [the note reader](../authoring/note-reader.md) does.

## Navigation stack

[Its page](../controls/NavigationStack.md) shows the path, the destinations and
the bar. What a path does to the pages it holds:

| You write | The user sees | The pages |
| --- | --- | --- |
| `path.append(.note(7))` | a push | a new page; the one beneath keeps its state |
| `path.removeLast()` | a pop | the page goes, and its state with it |
| `path = []` | the root | every page above it goes |
| `path = [.folder(2), .note(7)]` | the note, with the folder beneath | both made, as after two pushes |

`removeLast()` on an empty path stops the application, as on any array: at the
root there is nothing to go back from. A page is known by its value and its
place together, so the same value may be on the path twice, as two pages.

An object of your own can hold the path and name the moves, offered with
`.environment(_:)`; the stack takes the object's own binding,
`NavigationStack(router.$path)`.

Kept under a [`SceneKey`](../concepts/state-and-reactivity.md#state-kept-with-a-scene),
a path brings the user back to the same page at the next launch:

```swift
enum Route: Hashable, Codable {
    case note(Int)
    case settings
}

extension SceneKey where Value == [Route] {
    static let path = SceneKey("com.example.notes.path")
}

struct MainPage: View {
    @State(sceneKey: .path) private var path: [Route] = []

    var body: some View {
        NavigationStack($path) {
            VStack {
                Button("Note 7") { path.append(.note(7)) }
                Button("Settings") { path.append(.settings) }
            }
            .pageTitle("Notes")
        } destination: { route in
            switch route {
            case .note(let number): Text("Note \(number)").pageTitle("Note \(number)")
            case .settings: Text("Settings").pageTitle("Settings")
            }
        }
    }
}
```

Every window of the scene reads that one path, so two windows would move
together. Where the user opens several, keep the path in a plain `@State`.

## Tabs

[Its page](../controls/TabView.md) shows the selection and a stack in each tab.
Between the ways of switching:

| | `TabView` | `SidebarView` | [`Picker`](../controls/Picker.md) as `.tabBar` or `.segmented` |
| --- | --- | --- | --- |
| For | up to five parts of the application | many places, or places that change | what one page shows |
| A part left | kept as the user left it, its path too | made anew, unless its state is around it | the same page, showing something else |
| Goes | where a page goes | at the root of a window or a sheet | anywhere in a page |

A tab takes its words and picture from the page it shows; with a stack in the
tab, write `.pageTitle` and `.pageIcon` on the stack. A tab saying neither
is blank.

## Sidebar view

[Its page](../controls/SidebarView.md) shows the two halves, where the sidebar
is on each platform, and what it is made of. It is the outermost
arrangement of its window: put a stack or tabs in its detail, never the sidebar
view in them.

## Sheets

A [sheet](../controls/Sheet.md) and what else can be over a page:

| | Sheet | Popover | Overlay | Question | Window |
| --- | --- | --- | --- | --- | --- |
| Holds | a page or an arrangement | a few views | a notice, a player | words and buttons | all of an application's |
| Shows while | your state says so | your state says so | your `if` says so | the call waits | it is open |
| The user closes it | a swipe, Escape, the way back | a press beside it, Escape | only by what you put on it | by answering | its close button |
| and that writes | `false`, or nil | `false`, or nil | nothing | the call's answer | nothing |
| The page beneath | hears that it is covered, takes no input | hears nothing | takes every click beside it | waits | goes on |
| Its own `@State` | starts anew each time | with `isPresented:` lasts from one showing to the next | lives while it shows | none | lives with the window |

What is on top: the page, its overlays, the sheets in the order they showed,
and a question over them all. A sheet presented in a sheet is over it, and
closing a window takes away every sheet in it.

Write `.sheet` and `.popover` on a view that stays. When the view it is written
on leaves - a row deleted, a page popped - the sheet closes and its state turns
false. On a view choosing between two branches it
[stays through the switch](composition-and-identity.md#what-outlives-a-branch).

## What a view says of its page

What a window, a stack, a tab, a sidebar view's half or a sheet shows is on
a page. Nobody writes one: the view says what its page is, by modifiers
([Page](../controls/Page.md) lists them). Who is heard depends on where the
modifier goes:

| Written on | Heard |
| --- | --- |
| the view the page shows, or its `body` | everything a page can say |
| a `NavigationStack` or a `TabView` | `.pageTitle` and `.pageIcon`, for the tab it stands in; `.pageBackground`, the ground of each of its pages that says none; `.onLinkOpened` and `.onWindowCloseRequested` |
| a `SidebarView` | `.pageBackground`, `.onLinkOpened` and `.onWindowCloseRequested` |
| any view of the page, however deep | `.toolbar`, `.menuBar`, `.overlays`, `.sheet`, `.popover` |
| a view deeper in the page | nothing else |

So `.onAppearing` on a `NavigationStack` never runs, nor on a view whose body is
one: write it on the pages. What is not heard is left out, and the log says
which: `… says something of a page, written on a view no page shows`. A width, a
margin or a gesture on an arrangement is left out too, as it fills its place.
What a list's item holds belongs to no page: write the page's `.toolbar` on the
list, not in its rows.

A page's values follow their state. `.pageTitle(edited ? "Edited" : "Note")` is
said again as the body is built, and each value but `.pageIcon` takes a binding
as well: `.pageTitle($title)` changes the words with no body built.

An inset, too, belongs to what it is written on. On a page's content it is
in that page; on an arrangement it goes around all of its pages and stays
through a push ([SafeAreaInset](../controls/SafeAreaInset.md)). A scope that
[moves a view between panels](composition-and-identity.md#identity-across-layouts),
`.identityScope(keeping:)`, works inside one page only: on an arrangement it is
left out, and said.

### What names what

| Says it | It names |
| --- | --- |
| `.pageTitle` on a page in a stack | the page on its bar, and the window |
| `.pageTitle` on a page in no stack | the window; on a phone a bar shows it only while the page has an action or a search there |
| `.pageTitle` on a page in a tab | the tab, and the window while the tab is chosen |
| `.pageTitle` on a stack or tabs | the tab they are in |
| `.pageTitle` on tabs pushed on a stack | the bar and the window; their pages name the tabs alone |
| `.pageTitle` and `.pageIcon` on a sidebar's page | the application: in the title bar on Windows, at its end on a Mac, on the sidebar's own bar elsewhere |
| `window.title` | the window, while the page shown says no title |
| `.backButtonTitle` | the way back on the page pushed over this one, where the platform shows words there |

So on a phone, a page whose title should be seen goes in a
`NavigationStack`, even alone.

### What a page stands on

| The ground of | Is the first of these that is said |
| --- | --- |
| a page | its `.pageBackground`, that of the nearest arrangement around it, `window.background`, the platform's own |
| a page in a sheet | the same, with the arrangement around the view that presents the sheet |

So one `.pageBackground` on a stack grounds every page it pushes. A sheet, and a
sidebar over the detail that says no ground of its own, lay `window.background`
over the platform's own surface: their words are never on nothing, however
clear the window is.

### Coming and going

| What happens | The page that goes hears | The page that comes hears |
| --- | --- | --- |
| a window opens on a page | | `.onAppearing` |
| a window opens on a stack | | the root: `.onAppearing`, `.onNavigatedTo` |
| a push | `.onDisappearing`, `.onNavigatedFrom` | `.onAppearing`, `.onNavigatedTo` |
| a pop | `.onDisappearing`, then `.onDestroying` | `.onAppearing`, `.onNavigatedTo` |
| another tab | `.onDisappearing` | `.onAppearing` |
| the sidebar shown or hidden | the sidebar's page: `.onDisappearing` | the sidebar's page: `.onAppearing` |
| a sheet shows | the page beneath: as for a push | the sheet's page: as for a push |

The page that goes hears first. Where tabs or a sidebar view are between the
sheet and the page, the page hears only that it disappears or appears.
`.onCreated` runs once, as the view is made, and is where a page loads what it
shows; `.onAppearing` runs at every return. Minimizing the window or going to another application is neither: that is
[the window's phase](application-and-sessions.md#phases).

## When something is missing

| You see | Why | Write |
| --- | --- | --- |
| no title on an iPhone | the page is in no stack | a `NavigationStack` around it |
| tabs with no words | the pages say no title | `.pageTitle` and `.pageIcon` on each tab's page or stack |
| an action absent in a sheet; the log says `A sheet has no bar of its own` | no stack in the sheet | a `NavigationStack` there, or `.toolbar(.bottom)` |
| the stack's place empty; the log says `was left out of` | it is in a layout | the stack as the page, the layout inside it |
| a sheet that closes by itself | the view presenting it left | `.sheet` on a view that stays |
| a page that forgot what was typed | it was popped, or its `switch` chose another | its state in the view around it |
| the sidebar open although its state began `false` | a window with room for both opens it once | [SidebarView](../controls/SidebarView.md) says where |
