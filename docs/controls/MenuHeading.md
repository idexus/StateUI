<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# MenuHeading

Words heading the section of a menu they start - a `Text` written in a menu: nobody chooses them, and the entries after them, to the next line, are theirs.

```swift
@State var size = "M"
@State var count = 1

Text("Shirts: \(count), size \(size)")
    .contextMenu {
        Button("One more") { count += 1 }
        Text("Size")
        Picker(["S", "M", "L"], selection: $size)
    }
```

## Words over a group

A `Text` in a menu heads the entries after it, up to the next `Separator`. Nobody can choose it:

```swift
@State var size = "M"

Text("Shirt, size \(size)")
    .contextMenu {
        Text("Size")
        Picker(["S", "M", "L"], selection: $size)
    }
```

Its words may come from a state; its look is the menu's.

## Where platforms differ

- Android and Windows draw a line there and leave the words out, as the iPad's menu bar does.

## On each host

Layer: `structure`. It carries structure or protocol data rather than configuring a visual platform object.

Inherits: [TextElement](tiers/TextElement.md)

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
<tbody><tr></tr><tr><td>AppKit</td><td align="center">✅</td><td>1 ✅</td><td>an <code>NSMenuItem.sectionHeader</code></td></tr></tbody>
<tbody><tr></tr><tr><td>UIKit</td><td align="center">✅</td><td>1 ☑️</td><td>the title of its section's inline <code>UIMenu</code></td></tr></tbody>
<tbody><tr></tr><tr><td>Android Views</td><td align="center">✅</td><td>1 –</td><td>none: the line parting its section</td></tr></tbody>
<tbody><tr></tr><tr><td>WinUI 3</td><td align="center">✅</td><td>1 –</td><td>none: the line parting its section</td></tr></tbody>
<tbody><tr></tr><tr><td>GTK 4</td><td align="center">✅</td><td>1 ✅</td><td>the label of its <code>GMenu</code> section</td></tr></tbody>
<tbody><tr></tr><tr><td>Web</td><td align="center">✅</td><td>1 ✅</td><td>a <code>role=group</code> labelled with its words, shown over its section</td></tr></tbody>
</table>

Declared in `lib/StateUI/Core/Sources/Contracts/Elements/Menus/MenuHeadingContract.swift`.

## MenuHeading's own members

MenuHeading declares no members of its own.

## From [TextElement](tiers/TextElement.md)

The words an element shows: a control's caption, a text's or a field's words, a menu's caption and its items', a bar's label.

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td rowspan="2"><code>text</code></td><td>property</td><td><code>String</code></td><td>native</td><td align="center">✅</td><td align="center">☑️</td><td align="center">–</td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">UIKit: The iPad's menu bar shows no section's words - iPadOS draws no inline menu's title there - so a heading stands as its section's line; a context menu and a button's show them.<br>Android Views, WinUI 3: Its toolkit's menus head no section: a heading stands as the line parting its section, its words left out.</td></tr></tbody>
</table>
