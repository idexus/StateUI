<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# ContextMenu

The menu a view offers where the user asks for one - a secondary click, a long press.

```swift
@State var title = "Groceries"

Text(title)
    .contextMenu {
        Button("Rename") { title = "Shopping" }
        Button("Clear") { title = "" }
            .role(.destructive)
    }
```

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
        .onItemActivated { _ in }
    }
}
```

A menu that opens at a press is a [Menu](ButtonMenu.md). Nobody sees that a context menu is there, so keep what matters in
sight too.

## Where platforms differ

- On a disabled view a Mac and the Web open the menu with its entries dimmed; elsewhere it does not open.
- Android's and GNOME's show words alone, no pictures.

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
<thead><tr><th>Host</th><th>Created</th><th>Members (0)</th><th>Realization</th></tr></thead>
<tbody><tr></tr><tr><td rowspan="2">AppKit</td><td align="center">◐</td><td></td><td><code>NSMenu</code> / <code>NSMenuItem</code></td></tr>
<tr><td colspan="3">cannot openMenu on Text - AppKit's driver has no path for it yet</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2">UIKit</td><td align="center">◐</td><td></td><td><code>UIMenu</code> / <code>UIAction</code>; <code>UIContextMenuInteraction</code>; <code>UIMenuBuilder</code> menu bar</td></tr>
<tr><td colspan="3">cannot openMenu on Text - UIKit's driver has no path for it yet</td></tr></tbody>
<tbody><tr></tr><tr><td>Android Views</td><td align="center">✅</td><td></td><td><code>ContextMenu</code> / <code>SubMenu</code> / <code>MenuItem</code>; a menu bar's menus in the <code>Toolbar</code> overflow</td></tr></tbody>
<tbody><tr></tr><tr><td>WinUI 3</td><td align="center">✅</td><td></td><td><code>MenuFlyout</code> / <code>MenuBar</code></td></tr></tbody>
<tbody><tr></tr><tr><td>GTK 4</td><td align="center">✅</td><td></td><td><code>GMenu</code> in a <code>GtkPopoverMenu</code>; a menu bar as a <code>GtkMenuButton</code> main menu</td></tr></tbody>
<tbody><tr></tr><tr><td>Web</td><td align="center">✅</td><td></td><td>ARIA <code>menu</code> in a <code>popover</code>; a menu bar's menus under the bar's More button</td></tr></tbody>
</table>

Declared in `lib/StateUI/Core/Sources/Contracts/Elements/Menus/ContextMenuContract.swift`.

## ContextMenu's own members

ContextMenu declares no members of its own.
