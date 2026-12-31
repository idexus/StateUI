<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# ButtonMenu

The menu a button opens: its entries, shown under the button as a click asks - the whole button's click, or the part of a split button its own action leaves.

```swift
@State var sent = ""

Menu("Share") {
    Button("Mail") { sent = "mail" }
    Button("Message") { sent = "message" }
}
```

## A button that opens a menu

`Menu` in content is a button whose press opens its entries. Written on a menu bar or in another menu it is a menu there
([Menu](Menu.md)); the entries are the same:

```swift
@State var order = "Name"

Menu("Sort by \(order)") {
    Button("Name") { order = "Name" }
    Button("Date") { order = "Date" }
    Separator()
    Menu("More") {
        Button("Size") { order = "Size" }
    }
}
```

An arrow says that a menu opens. `.showsMenuArrow(false)` takes it away, for a picture that says it by itself:

```swift
@State var said = ""

Menu {
    Button("Rename") { said = "rename" }
    Button("Delete") { said = "delete" }.role(.destructive)
} label: {
    Label("More", icon: .more)
}
.shows(.iconOnly)
.showsMenuArrow(false)
```

## A button with an action and a menu

`.menu` on a `Button` splits it: its press is its own action, and the arrow beside it opens the entries.

```swift
@State var said = ""

Button("Send") { said = "sent" }
    .menu {
        Button("Send later") { said = "scheduled" }
        Button("Save as draft") { said = "draft" }
    }
```

## What stands in it

A `Button`, a `Link`, a `Toggle` with its check, a `Picker` whose values are a group, a `Text` heading the entries after
it, a `Separator` and another `Menu`. Nothing else compiles.

```swift
@State var wraps = true
@State var size = "Medium"

Menu("View") {
    Toggle("Wrap lines", isOn: $wraps)
    Separator()
    Text("Text size")
    Picker(["Small", "Medium", "Large"], selection: $size)
}
```

A choice of one value that should always be in sight is a [Picker](Picker.md) among views, not a menu.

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
<tbody><tr></tr><tr><td>AppKit</td><td align="center">✅</td><td></td><td>the host's <code>NSButton</code> popping its <code>NSMenu</code>, a split one's arrow a part of its own; on the bar at the page's foot a split one's arrow is a button beside it</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2">UIKit</td><td align="center">◐</td><td></td><td><code>UIButton.menu</code>, opened by a tap or held</td></tr>
<tr><td colspan="3">cannot read the menu ToolbarButton opens: its bar button opens none - UIKit's driver has no path for it yet</td></tr></tbody>
<tbody><tr></tr><tr><td>Android Views</td><td align="center">✅</td><td></td><td><code>PopupMenu</code> at the button, opened by a click or held</td></tr></tbody>
<tbody><tr></tr><tr><td>WinUI 3</td><td align="center">✅</td><td></td><td><code>DropDownButton</code>, <code>SplitButton</code></td></tr></tbody>
<tbody><tr></tr><tr><td>GTK 4</td><td align="center">✅</td><td></td><td><code>GtkMenuButton</code>, <code>AdwSplitButton</code></td></tr></tbody>
<tbody><tr></tr><tr><td>Web</td><td align="center">✅</td><td></td><td><code>aria-haspopup</code> button opening an ARIA <code>menu</code>, or held for it</td></tr></tbody>
</table>

Declared in `lib/StateUI/Core/Sources/Contracts/Elements/Menus/ButtonMenuContract.swift`.

## ButtonMenu's own members

ButtonMenu declares no members of its own.
