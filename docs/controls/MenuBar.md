<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# MenuBar

The menus a page or an arrangement declares for the menu bar, joining the menus of the same id declared around it.

```swift
@State var saved = false

Text(saved ? "Saved" : "Not saved")
    .menuBar {
        Menu("File") {
            Button("Save") { saved = true }
        }
        .joins(.file)
    }
```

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

## On each host

Layer: `structure`. It carries structure or protocol data rather than configuring a visual platform object.

Inherits nothing: every member below is its own.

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
<thead><tr><th>Host</th><th>Created</th><th>Members (1)</th><th>Realization</th></tr></thead>
<tbody><tr></tr><tr><td>AppKit</td><td align="center">✅</td><td>1 ✓</td><td><code>NSMenu</code> / <code>NSMenuItem</code></td></tr></tbody>
<tbody><tr></tr><tr><td>UIKit</td><td align="center">✅</td><td>1 ✓</td><td><code>UIMenu</code> / <code>UIAction</code>; <code>UIContextMenuInteraction</code>; <code>UIMenuBuilder</code> menu bar</td></tr></tbody>
<tbody><tr></tr><tr><td>Android Views</td><td align="center">✅</td><td>1 ✅</td><td><code>ContextMenu</code> / <code>SubMenu</code> / <code>MenuItem</code>; a menu bar's menus in the <code>Toolbar</code> overflow</td></tr></tbody>
<tbody><tr></tr><tr><td>WinUI 3</td><td align="center">✅</td><td>1 ✅</td><td><code>MenuFlyout</code> / <code>MenuBar</code></td></tr></tbody>
<tbody><tr></tr><tr><td>GTK 4</td><td align="center">✅</td><td>1 ✅</td><td><code>GMenu</code> in a <code>GtkPopoverMenu</code>; a menu bar as a <code>GtkMenuButton</code> main menu</td></tr></tbody>
<tbody><tr></tr><tr><td>Web</td><td align="center">✅</td><td>1 ✅</td><td>ARIA <code>menu</code> in a <code>popover</code>; a menu bar's menus under the bar's More button</td></tr></tbody>
</table>

Declared in `lib/StateUI/Core/Sources/Contracts/Elements/Menus/MenuBarContract.swift`.

## MenuBar's own members

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `order` | `.menuBar(order:_:)` | `Int` | Where the declaration's menus and sections stand among the others: lower earlier. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.

How far each platform takes them:

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td rowspan="2"><code>order</code></td><td>property</td><td><code>Int</code></td><td>stateUI</td><td align="center">✓</td><td align="center">✓</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: read the menu of Window: menu items built from the tree at the read, not the main menu<br>UIKit: only through the host's own: read the menu of Window: the host's menu bar entries, not UIKit's main menu</td></tr></tbody>
</table>
