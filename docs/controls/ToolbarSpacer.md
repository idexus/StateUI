<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# ToolbarSpacer

Room on a bar: the bar's own flexible space, sharing the bar's free room as the bar shares it, or given a width, the bar's fixed space of that width.

```swift
@State var page = 1

Text("Page \(page)")
    .toolbar(.bottom) {
        Button("Back") { page -= 1 }
        Spacer()
        Button("Next") { page += 1 }
    }
```

## Room on the bar

A `Spacer` between items shares the bar's free room, and with a width is a gap of that length:

```swift
struct Player: View {
    @State private var playing = false

    var body: some View {
        Text(playing ? "Playing" : "Paused")
            .toolbar(.bottom) {
                Button("Back") { playing = false }
                Spacer()
                Button(playing ? "Pause" : "Play") { playing.toggle() }
                Spacer().width(12)
                Button("Stop") { playing = false }
            }
    }
}
```

## Where platforms differ

- A Mac's bars and the bar at the foot on an iPhone, an iPad and the Web keep room. The others put their items at the
  edges, so say where an item belongs with `.placement(at: .start)`.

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
<tbody><tr></tr><tr><td>AppKit</td><td align="center">✅</td><td>1 ☑️</td><td><code>NSToolbarItem.Identifier.flexibleSpace</code>, <code>.space</code>; a view on the strip at the page's foot</td></tr></tbody>
<tbody><tr></tr><tr><td>UIKit</td><td align="center">✅</td><td>1 ☑️</td><td><code>UIBarButtonItem.flexibleSpace()</code>, <code>fixedSpace(_:)</code> in the <code>UIToolbar</code> at the page's foot</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2">Android Views</td><td align="center">–</td><td>1 –</td><td>none</td></tr>
<tr><td colspan="3">Android's toolbar packs its actions at its end: it keeps no room among them.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2">WinUI 3</td><td align="center">–</td><td>1 –</td><td>none</td></tr>
<tr><td colspan="3">WinUI's command bar stands its commands one after another: it keeps no room among them.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2">GTK 4</td><td align="center">–</td><td>1 –</td><td>none</td></tr>
<tr><td colspan="3">GNOME's header bar and action bar pack their buttons at their edges: they keep no room among them.</td></tr></tbody>
<tbody><tr></tr><tr><td>Web</td><td align="center">✅</td><td>1 ☑️</td><td>a <code>div</code> among the groups at the page's foot, flexible or as wide as it says; none on the window's bar</td></tr></tbody>
</table>

Declared in `lib/StateUI/Core/Sources/Contracts/Elements/Menus/ToolbarSpacerContract.swift`.

## ToolbarSpacer's own members

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `width` | `Spacer().width(_:)` | `Double` | The width of a fixed space; unsaid, the space is flexible. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.

How far each platform takes them:

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td rowspan="2"><code>width</code></td><td>property</td><td><code>Double</code></td><td>adaptive</td><td align="center">☑️</td><td align="center">☑️</td><td align="center">–</td><td align="center">–</td><td align="center">–</td><td align="center">☑️</td></tr>
<tr><td colspan="9">AppKit: A window's toolbar keeps its fixed space at its own width; the strip at a page's foot stands it as wide as it says.<br>UIKit: A navigation bar keeps its own room between its items: room stands on the bar at a page's foot.<br>Android Views: Android's toolbar packs its actions at its end: it keeps no room among them.<br>WinUI 3: WinUI's command bar stands its commands one after another: it keeps no room among them.<br>GTK 4: GNOME's header bar and action bar pack their buttons at their edges: they keep no room among them.<br>Web: The window's bar keeps no room between its parts, its title centered between them: room stands on the bar at a page's foot.</td></tr></tbody>
</table>
