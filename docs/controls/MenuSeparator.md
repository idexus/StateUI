<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# MenuSeparator

A line between a menu's entries, grouping the ones before it apart from the ones after.

```swift
@State var chosen = ""

Text("Report.pdf")
    .contextMenu {
        Button("Open") { chosen = "open" }
        Button("Rename") { chosen = "rename" }
        Separator()
        Button("Delete") { chosen = "delete" }.role(.destructive)
    }
```

## A line in a menu

A `Separator` parts the entries before it from those after. One at the start, at the end or right after another is not
drawn, so an entry that is hidden leaves no stray line:

```swift
@State var chosen = ""
@State var canDelete = false

Text(chosen)
    .contextMenu {
        Button("Open") { chosen = "open" }
        Separator()
        if canDelete {
            Button("Delete") { chosen = "delete" }
        }
    }
```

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
<tbody><tr></tr><tr><td>AppKit</td><td align="center">✅</td><td></td><td>a separator <code>NSMenuItem</code></td></tr></tbody>
<tbody><tr></tr><tr><td>UIKit</td><td align="center">✅</td><td></td><td>a group break in a <code>UIMenu</code></td></tr></tbody>
<tbody><tr></tr><tr><td>Android Views</td><td align="center">✅</td><td></td><td>a group divider in a menu</td></tr></tbody>
<tbody><tr></tr><tr><td>WinUI 3</td><td align="center">✅</td><td></td><td><code>MenuFlyoutSeparator</code></td></tr></tbody>
<tbody><tr></tr><tr><td>GTK 4</td><td align="center">✅</td><td></td><td>a section break in a <code>GMenu</code></td></tr></tbody>
<tbody><tr></tr><tr><td>Web</td><td align="center">✅</td><td></td><td><code>role=separator</code> in an ARIA <code>menu</code></td></tr></tbody>
</table>

Declared in `lib/StateUI/Core/Sources/Contracts/Elements/Menus/MenuSeparatorContract.swift`.

## MenuSeparator's own members

MenuSeparator declares no members of its own.
