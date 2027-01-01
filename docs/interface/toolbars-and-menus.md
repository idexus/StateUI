# Toolbars and menus

Write a command once as a `Button`. Use it on the page, in a toolbar or
in a menu. The surrounding container chooses how the command appears.

| You want | Write |
| --- | --- |
| the page's main actions | [`.toolbar { }`](../controls/Toolbar.md) |
| actions or a status at the page's foot | `.toolbar(.bottom) { }` |
| the tools of one panel, inside the page | [`Toolbar { }`](../controls/Toolbar.md) |
| actions that belong together | [`ToolbarGroup`](../controls/ToolbarGroup.md) |
| a rare action, out of the way | `.placement(at: .overflow)`, the bar's More menu |
| a search on the bar | [`SearchField` in `.toolbar(.searchEdge)`](#a-search-on-a-bar) |
| every command, on a Mac's or an iPad's menu bar | [`.menuBar { }`](../controls/MenuBar.md) |
| what can be done with one thing | [`.contextMenu { }`](../controls/ContextMenu.md) |
| several commands behind one button | [`Menu`](../controls/ButtonMenu.md) |
| one command, and rarer ones beside it | [`.menu { }` on the `Button`](../controls/ButtonMenu.md) |
| a bar in the application's colors | [`.barBackground`, `.barForegroundColor`](#the-bars-look) |

Keep important commands on the page or its toolbar. A context menu is
hidden until the user opens it, and a narrow toolbar can move actions into
[overflow](#a-bar-with-no-room).

## One command, three places

```swift
struct NotePage: View {
    @State private var title = "Groceries"
    @State private var copies = 0

    private var duplicate: Button {
        Button {
            copies += 1
        } label: {
            Label("Duplicate", icon: .copy)
        }
        .isEnabled(!title.isEmpty)
    }

    private var clear: Button {
        Button("Clear the title") { title = "" }
            .role(.destructive)
    }

    var body: some View {
        Text("\(title), copied \(copies) times")
            .pageTitle("Note")
            .contextMenu {
                duplicate
                Separator()
                clear
            }
            .toolbar {
                duplicate
                clear.placement(at: .overflow)
            }
            .menuBar {
                Menu("File") {
                    duplicate.keyboardShortcut("d")
                    Separator()
                    clear
                }
                .joins(.file)
            }
    }
}
```

Choose **Duplicate** twice from different places. The count reaches 2.
Choose **Clear the title** and all three copies of **Duplicate** become
disabled. The computed property shares the action and its enabled condition.
Each place creates its own item.

If a bar omits a modifier, check the log. For example, a width set on a
button produces `A Button on a bar is its words, its picture, its look there
and what it does: width written on it was left out`.

| Written on the `Button` | Among views | On a bar | In a menu |
| --- | --- | --- | --- |
| words | shown | shown where there is no picture, else its name and its tip | shown; with none it is in no menu |
| a picture | beside the words | alone | beside the words, where the platform's menus draw pictures |
| `.shows(.textAndIcon)`, `.shows(.textOnly)` | yes | yes | no |
| `.isEnabled`, `.isVisible`, `.id`, `.keyboardShortcut` | yes | yes | yes |
| `.role(.destructive)` | yes | yes | yes |
| `.role(.primary)`, `.role(.cancel)` | yes | left out | left out |
| `.menu { }` | a split button | a split button | a submenu, the button's own action first |
| `.contextMenu { }` | at a long press or the other mouse button | at a long press, where there is no `.menu` | more entries of that submenu |
| a color, a font, a shape, a style | yes | [on the Web](#the-bars-look) | left out |
| a size, a margin, `content:` | yes | left out | left out |
| a gesture, a handle, a handler besides its action | yes | keeps it off the bar | keeps it out of the menu |

Give a keyboard shortcut to one of the places: two as near the keyboard compete
for it, and the log says so ([a shortcut](keyboard.md#a-shortcut)). In a context
menu it is only shown.

Where each place is:

| | `.toolbar` | `.menuBar` | `.contextMenu` |
| --- | --- | --- | --- |
| Mac | the window's toolbar | the system's menu bar | the other mouse button |
| iPhone | the page's bar | in More, after the toolbar actions | a long press |
| iPad | the page's bar | the system's menu bar | a long press, the other mouse button |
| Android | the page's bar | behind the bar's overflow, after the actions | a long press, the other mouse button |
| Windows | the title bar | a menu bar in the window | the other mouse button, a long press |
| GNOME | the header bar | the header bar's main menu | the other mouse button, a long press |
| Web | the bar over the page | behind the bar's More | the other mouse button, a long press |

### Several commands at once

A function under a builder returns what the closure would, so two menus, or a
bar and a panel, share a list:

```swift
struct DrawingPanel: View {
    @State private var snaps = false
    @State private var status = "Ready"

    @MenuBuilder private func options() -> MenuEntries {
        Toggle("Snap to the grid", isOn: $snaps)
        Button("Reset") { snaps = false }
    }

    var body: some View {
        VStack {
            Toolbar {
                Button("Save") { status = "Saved" }
                Menu("Options") { options() }
            }
            Text(snaps ? "Snapping" : "Drawing freely")
                .contextMenu { options() }
        }
        .toolbar(.bottom) { Text(status) }
    }
}
```

| Builder | Returns | For |
| --- | --- | --- |
| `@MenuBuilder` | `MenuEntries` | the entries of any menu |
| `@ToolbarGroupBuilder` | `ToolbarGroupContent` | the items of one `ToolbarGroup` |
| `@ToolbarBuilder` | `ToolbarContent` | a bar's items and groups |

An `if` works in each, and so does an array, `files.map { … }`; a `for` does
not. Give an `.id` to what is beside an `if` and to each of an array that
changes.

## Toolbars

[Toolbar](../controls/Toolbar.md) shows the items a bar takes and where each
is. An ordinary view does not compile there. Which bar an item is on
follows from where `.toolbar` is written:

| `.toolbar { }` on | Its items are |
| --- | --- |
| any view of a page | on that page's bar, while the page is shown |
| a `NavigationStack` or a `TabView` | on the bar of every page it shows, beside the page's own |
| a `SidebarView` | over the detail; over the sidebar with [`.placement(.sidebar)`](../controls/ToolbarGroup.md) |

A page pushed onto a stack shows its own items and none of the page's beneath.
The items are built with the body that declares them, so Save enables itself as
the state it reads changes. On a disabled view they are disabled with it.

Whether the page has a bar follows from where it is:

| The page is | A bar at its top | A bar at its foot |
| --- | --- | --- |
| in a `NavigationStack` | the stack's, with the title and the way back | with `.toolbar(.bottom)` |
| in a sidebar view's half | that half's | with `.toolbar(.bottom)` |
| alone in a window, including a tab outside a stack | On mobile, an action or search gives the page a bar. On iPhone, a menu alone also creates one. On the Web, a visible title, action, search or menu creates a bar. Desktop pages use the window's bar. | with `.toolbar(.bottom)` |
| alone in a sheet, or in a tab of tabs alone in a sheet | none | with `.toolbar(.bottom)` |

A sheet containing a plain page or tabs needs a `NavigationStack` to show
top actions. Without it, their shortcuts also do nothing and the log says
`A sheet has no bar of its own: the toolbar of a page in it stands nowhere until the sheet holds a NavigationStack`.

For a `SidebarView` inside a sheet, iPhone, iPad, Android and GNOME show
each side's actions on its own bar. On the other platforms, put the stack
in the detail to create the bar. The Web shows both sides' actions there.
macOS and Windows show only the detail's actions.

`.showsNavigationBar(false)` hides the top bar and its items. The bottom
bar remains visible.

Items at one edge stand by their `order:`, lower first. At the same order, what
an arrangement declares is at the edge, and what the page declares nearer
the title.

### A bar with no room

| | What does not fit goes |
| --- | --- |
| Mac | behind the toolbar's own overflow; the way back and the search stay |
| iPhone, iPad | into the system's menu at the bar's end |
| Android | behind the bar's overflow, words and status too |
| Windows | behind the bar's More |
| GNOME, Web, a Mac's sheet and its sidebar's part | behind More, whole groups, the last in reading order first |

On the last of them the title shortens first, then a search folds into its
magnifier, then groups leave. So write first what must stay, put what is rare in
the overflow yourself, `.placement(at: .overflow)`, and try the window at its
narrowest.

## The bar's look

What a bar says, its page says. How it looks, the arrangement around the page
says, so it is the same on every page:

```swift
struct Shop: View {
    @State private var path: [Int] = []

    var body: some View {
        NavigationStack($path) {
            Button("Open product 1") { path.append(1) }
                .pageTitle("Shop")
        } destination: { product in
            Text("Product \(product)").pageTitle("Product \(product)")
        }
        .barBackground(.indigo)
        .barForegroundColor(.white)
    }
}
```

| The bar of | Takes each value from |
| --- | --- |
| a page | the nearest arrangement around it that says one, so a stack further in has a bar of its own look |
| a sidebar | its own `SidebarView`, and nothing around that |
| a stack in a sheet | itself, else the bar over the view that presents the sheet |
| a `Toolbar` in content | itself, else `Style<Toolbar>` |

Unsaid, the bar keeps the platform's own material, which follows the system's
theme and its next look: leave it so unless the bar carries a brand. With a
background and no foreground color, words are light on a dark background and
dark on a light one. [BarElement](../controls/tiers/BarElement.md) lists the
values, and each arrangement's page what every platform does with them. In full
screen a Mac draws the bar itself, and none of them reaches it.

### Buttons in the application's look

A platform's own bar draws its buttons itself: AppKit, UIKit, Android, Windows
and GNOME keep their look whatever is written on an item. On the Web StateUI
draws the bar, and there an item, or a style for every item of its kind, says
its background, its shape, its outline, its padding, its words' font and color,
and its look under the pointer:

```swift
@MainActor
enum BarStyles {
    static var sheet: StyleSheet {
        StyleSheet {
            Style<ToolbarGroup>(.toolbarGroup)
                .background(.white)
                .shape(.roundedRectangle(12))
                .padding(3)
                .spacing(2)

            Style<Button>(.toolbarButton)
                .shape(.roundedRectangle(9))
                .padding(horizontal: 12, vertical: 0)
                .controlState(.hovered) { $0.background(Color(hex: 0xEEF1F4)) }
            Style<Button>(.toolbarButton(.bottom))
                .font(.weight(.regular))
        }
    }
}
```

| Item | Style on every bar | What changes at a page's foot and in a `Toolbar` |
| --- | --- | --- |
| `Button`, `Menu`, `Link`, `Picker` | `Style<Button>(.toolbarButton)` | `Style<Button>(.toolbarButton(.bottom))` |
| `Toggle` | `Style<Toggle>(.toolbarToggle)` | `Style<Toggle>(.toolbarToggle(.bottom))` |
| `ToolbarGroup`, an item alone | `Style<ToolbarGroup>(.toolbarGroup)` | `Style<ToolbarGroup>(.toolbarGroup(.bottom))` |
| `Text` | `Style<Text>(.toolbarText)` | `Style<Text>(.toolbarText(.bottom))` |
| `Label` | `Style<Label>(.toolbarLabel)` | `Style<Label>(.toolbarLabel(.bottom))` |

A page's own `Style<Button>()` never reaches a bar. An item asking for a style by
its key wears that one, and what is written on the item is over both.
`.barItemLook` - `.glass`, `.plain` or `.rounded` - gives all the items a look
at once, and `.barGroupSpacing` the room between groups. Unless said, the Web's
are plain, but on a touch screen a page's foot and a `Toolbar` stand theirs on
glass. Both are said of a page's two bars, and
[`at: .top` or `at: .bottom`](../controls/tiers/BottomBarElement.md) of one. A
[`Toolbar`](../controls/Toolbar.md) in content on a Mac takes all three
looks. On iPhone and iPad it takes `.plain` and `.glass`.

## A search on a bar

A [`SearchField`](../controls/ToolbarSearchField.md) is on the bar it is
written on. How, is the platform's:

| Platform | On the top bar | At the page's foot, and in a `Toolbar` |
| --- | --- | --- |
| Mac | the toolbar's own search, at its end | a field in the free room, else a magnifier |
| iPhone | under the title, or a magnifier | at the foot the system's own; in a `Toolbar` a field in the free room, else a magnifier |
| iPad | the navigation bar's own | a field in the free room, else a magnifier |
| Android | a magnifier opening the field across the bar | the same |
| Windows | a box in the middle of the title bar | a box in the free room, else a magnifier |
| GNOME | a magnifier revealing a search bar under the header bar | a field in the free room, else a magnifier |
| Web | a field at the bar's end, else a magnifier | a field in the free room, else a magnifier |

A field in the free room parts the items as they are written: those before it
are before it, those after it after. A magnifier opens the field across the
whole bar, until the field gives up the keyboard holding no words - the
platform's own search, on Android and at the top on an iPhone, an iPad and GNOME,
until the user closes it.

`.toolbar(.searchEdge)` chooses the edge by the device, never by the window's
width, and everything in its block goes there. To choose by a rule of your own,
write the edge: `.toolbar(narrow ? .bottom : .top) { … }`. Items whose edge
changes are made anew on the other bar: what they show is safe in its state, and
a search gives up the keyboard.

## A toolbar in content

A page has its bars; a panel, an editor or a card inside it can have a
[`Toolbar`](../controls/Toolbar.md) of its own:

| | `.toolbar { }` | `Toolbar { }` |
| --- | --- | --- |
| Goes | on the page's bar, the platform's place for it | where it is written, as wide as its room |
| Holds | what the page, its views and the arrangements around it declare | what its own closure says |
| Has a title and a way back | in a stack | never |
| Takes its look from | the arrangement around the page | itself, or `Style<Toolbar>` |
| Has a search | one for the page's two bars | one of its own |
| With no toolbar items | a title, menu or navigation can still require a bar | takes no room |

## Menu bars and context menus

A [`Menu`](../controls/Menu.md) holds the same entries wherever it is written.
Whose menus the menu bar shows follows the pages: those of the page shown, with
those of every arrangement around it.

A menu with the `.id` of one declared further out, or joining the same platform
menu, becomes one menu with it. An entry with the `.id` of one there takes its
place while its page is shown:

```swift
struct DraftPage: View {
    @State private var text = ""
    @State private var saved = ""

    var body: some View {
        TextEditor($text)
            .pageTitle("Draft")
            .menuBar {
                Menu("File") {
                    Button("Save") { saved = text }
                        .id("save")
                        .isEnabled(text != saved)
                        .keyboardShortcut("s")
                }
                .joins(.file)
            }
    }
}

struct Drafts: View {
    @State private var path: [Int] = []
    @State private var count = 1

    var body: some View {
        NavigationStack($path) {
            Button("Open draft \(count)") { path.append(count) }
                .pageTitle("Drafts")
        } destination: { _ in
            DraftPage()
        }
        .menuBar {
            Menu("File") {
                Button("Add a draft") { count += 1 }
                // Dimmed until a page with something to save shows its own.
                Button("Save") {}
                    .id("save")
                    .isEnabled(false)
            }
            .joins(.file)
        }
    }
}
```

While the draft shows, File holds "Add a draft" and the draft's own Save; back at
the list, the dimmed one returns. The page's other entries are after the
arrangement's, behind a line. `.menuBar(order:)` moves a declaration's menus and
sections among the others, lower earlier.

So declare a menu where its commands act: on every page only what every page can
do.

A `Button` with a `.menu` or a `.contextMenu` of its own becomes a submenu in a
menu: its own action first, then those entries, behind a line. A `Menu` holds one
set of entries: a `.contextMenu` written on one is reported and left out, so put
the entries inside it.

## When something is missing

| You see | Why | Write |
| --- | --- | --- |
| a button missing from the bar; the log says `it stands on no bar` | it has neither words nor a picture, or a gesture, a handle or another event's handler is written on it | the action alone in the button, the rest on the page |
| no action on a sheet's bar | no stack around the page shown brings the sheet a bar | a `NavigationStack` around it, or `.toolbar(.bottom)` |
| an action declared in a list's row on no bar | a row belongs to no page | `.toolbar` on the list |
| a search that does not appear | `.onTextChanged` on it, or another search on the page's other bar | the state it writes, read; one search a page |
| no menus on Android | a standalone page needs a top bar for [its menus](../controls/MenuBar.md#where-platforms-differ) | add a toolbar action or search, or put the page in a `NavigationStack` |
| an entry changing places as another comes and goes | entries with no `.id` are known by their place | an `.id` on each |
| words where a picture was asked for | the application holds no picture of that name | the file in `Resources/Images`, or an icon of the library's |
