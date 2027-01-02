<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# Anchor

Keeps modifiers on a composed view or `ViewScope` active when its content switches branches. For example, a sheet attached to the scope stays open when an edit replaces the button underneath. The anchor itself draws nothing.

```swift
@State var name = ""
@State var editing = false

ViewScope {
    if name.isEmpty {
        Button("Add name") { editing = true }
    } else {
        Button("Edit \(name)") { editing = true }
    }
}
.sheet(isPresented: $editing) {
    VStack {
        TextField($name)
        Button("Done") { editing = false }
    }
}
```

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
<tbody><tr></tr><tr><td>AppKit</td><td align="center">✅</td><td></td><td>structure</td></tr></tbody>
<tbody><tr></tr><tr><td>UIKit</td><td align="center">✅</td><td></td><td>structure</td></tr></tbody>
<tbody><tr></tr><tr><td>Android Views</td><td align="center">✅</td><td></td><td>structure</td></tr></tbody>
<tbody><tr></tr><tr><td>WinUI 3</td><td align="center">✅</td><td></td><td>structure</td></tr></tbody>
<tbody><tr></tr><tr><td>GTK 4</td><td align="center">✅</td><td></td><td>structure</td></tr></tbody>
<tbody><tr></tr><tr><td>Web</td><td align="center">✅</td><td></td><td>structure</td></tr></tbody>
</table>

Declared in `lib/StateUI/Core/Sources/Contracts/Elements/Structure/AnchorContract.swift`.

## Anchor's own members

Anchor declares no members of its own.
