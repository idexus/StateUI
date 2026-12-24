<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# Overlay

A view a window lays over its page, under its sheets; a sheet lays its own over itself.

```swift
@State var offline = true

Toggle($offline)
    .overlays {
        if offline {
            Text("Working offline")
                .alignment(horizontal: .center, vertical: .top)
        }
    }
```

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

| Declared on | It stands over |
| --- | --- |
| the window's page, or an arrangement there | every page, under the window's sheets |
| a page of a stack | that page, while it is shown |
| a sheet's page | that sheet |

Something over one part of a page is a [ZStack](ZStack.md); a question that waits for an answer `window.alert` or
`window.confirm`; a page over the window a [Sheet](Sheet.md).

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
<tbody><tr></tr><tr><td>AppKit</td><td align="center">✅</td><td></td><td>pass-through <code>NSView</code> above the page</td></tr></tbody>
<tbody><tr></tr><tr><td>UIKit</td><td align="center">✅</td><td></td><td>pass-through <code>UIView</code> above the page</td></tr></tbody>
<tbody><tr></tr><tr><td>Android Views</td><td align="center">✅</td><td></td><td>top child of a <code>FrameLayout</code></td></tr></tbody>
<tbody><tr></tr><tr><td>WinUI 3</td><td align="center">✅</td><td></td><td>top layer of a root <code>Grid</code></td></tr></tbody>
<tbody><tr></tr><tr><td>GTK 4</td><td align="center">✅</td><td></td><td>custom <code>GtkWidget</code> in the window's <code>GtkOverlay</code></td></tr></tbody>
<tbody><tr></tr><tr><td>Web</td><td align="center">✅</td><td></td><td><code>&lt;div&gt;</code> layered over the page</td></tr></tbody>
</table>

Declared in `lib/StateUI/Core/Sources/Contracts/Elements/Slots/OverlayContract.swift`.

## Overlay's own members

Overlay declares no members of its own.
