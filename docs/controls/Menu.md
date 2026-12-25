<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# Menu

A menu: a caption and the entries it opens - on the menu bar, or one level down inside another menu.

```swift
@State var order = "Name"

Text("Sorted by \(order)")
    .menuBar {
        Menu("View") {
            Menu("Sort by") {
                Button("Name") { order = "Name" }
                Button("Date") { order = "Date" }
            }
        }
    }
```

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

## On each host

Layer: `structure`. It carries structure or protocol data rather than configuring a visual platform object.

Inherits: [TextElement](tiers/TextElement.md) · [IconElement](tiers/IconElement.md) · [EnabledElement](tiers/EnabledElement.md)

| Mark | Meaning |
| :---: | --- |
| ✅ | Proven by every test of it that ran on that host. |
| ☑️ | Proven, the host recording what is missing. |
| ✓ | Proven only through the host's own entry or record, not the toolkit's; it counts as met. |
| – | Never on that host's family, which meets the contract there. |
| 🧩 | Left to the application, which registers its own control for it with that host. |
| ❌ | A test of it failed. |
| ◐ | Some of its tests proved it, another could not run or read. |
| · | The driver cannot yet do or read what its test needs. |
| ⏸ | Its test waits on a member the host does not realize. |
| ⌛ | Said at another revision of its family than it stands at. |
| empty | Not realized, or no run - the note says which. |

See [the dictionary](README.md) for how a mark is given.

<table>
<thead><tr><th>Host</th><th>Created</th><th>Members (3)</th><th>Realization</th></tr></thead>
<tbody><tr></tr><tr><td>AppKit</td><td align="center">✅</td><td>3 ✅</td><td><code>NSMenu</code> / <code>NSMenuItem</code></td></tr></tbody>
<tbody><tr></tr><tr><td>UIKit</td><td align="center">✅</td><td>2 ✅ · 1 ☑️</td><td><code>UIMenu</code> / <code>UIAction</code>; <code>UIContextMenuInteraction</code>; <code>UIMenuBuilder</code> menu bar</td></tr></tbody>
<tbody><tr></tr><tr><td>Android Views</td><td align="center">✅</td><td>2 ✅ · 1 –</td><td><code>ContextMenu</code> / <code>SubMenu</code> / <code>MenuItem</code>; a menu bar's menus in the <code>Toolbar</code> overflow</td></tr></tbody>
<tbody><tr></tr><tr><td>WinUI 3</td><td align="center">✅</td><td>3 ✅</td><td><code>MenuFlyout</code> / <code>MenuBar</code></td></tr></tbody>
<tbody><tr></tr><tr><td>GTK 4</td><td align="center">✅</td><td>2 ✅ · 1 –</td><td><code>GMenu</code> in a <code>GtkPopoverMenu</code>; a menu bar as a <code>GtkMenuButton</code> main menu</td></tr></tbody>
<tbody><tr></tr><tr><td>Web</td><td align="center">✅</td><td>3 ✅</td><td>ARIA <code>menu</code> in a <code>popover</code>; a menu bar's menus under the bar's More button</td></tr></tbody>
</table>

Declared in `lib/StateUI/Core/Sources/Contracts/Elements/Menus/MenuContract.swift`.

## Menu's own members

Menu declares no members of its own.

## From [TextElement](tiers/TextElement.md)

The words an element shows: a control's caption, a text's or a field's words, a menu's caption and its items', a bar's label.

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td><code>text</code></td><td>property</td><td><code>String</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
</table>

## From [IconElement](tiers/IconElement.md)

The picture an element shows beside or for its words: a button's, a toolbar label's, a menu entry's, a page's.

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td rowspan="2"><code>icon</code></td><td>property</td><td><code>ImageSource</code></td><td>adaptive</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">✅</td><td align="center">–</td><td align="center">✅</td></tr>
<tr><td colspan="9">Android Views: Android's menus - a view's context menu, a bar's overflow and its submenus - draw their entries' words alone.<br>GTK 4: GNOME's menus show words alone, no picture beside them.</td></tr></tbody>
</table>

## From [EnabledElement](tiers/EnabledElement.md)

Whether the user's hand reaches an element: a view, a menu, an entry in one, a toolbar's group.

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td rowspan="2"><code>isEnabled</code></td><td>property</td><td><code>Bool</code></td><td>native</td><td align="center">✅</td><td align="center">☑️</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">UIKit: UIKit holds no menu out of reach itself: each of its entries is.</td></tr></tbody>
</table>
