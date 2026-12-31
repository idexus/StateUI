<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# ScrollEdge

A view's word on how rows scrolling past some edges of its room show where a bar or an inset stands over them - the nearest view naming an edge says it. It has no view of its own.

```swift
Grid { ScrollView { Text("Messages") } }
    .ignoresSafeArea(.vertical)
    .scrollEdge(.hard, at: .top)
```

## Rows under a bar

`.scrollEdge` says how rows show where they pass under a bar or an [inset](SafeAreaInset.md):

| Word | The rows |
| --- | --- |
| `.automatic`, unless said | end as the platform's own do: softly, or at a line |
| `.hard` | are cut at the edge, along a line |
| `.none` | show through as they are |

```swift
ScrollView {
    VStack { ForEach(1...60) { Text("Row \($0)") } }
}
.ignoresSafeArea(.all)
.safeAreaInset(edge: .top) {
    Text("Today").font(.headline).padding(12)
}
.scrollEdge(.hard, at: .top)
```

Written on a `NavigationStack` it is every page's, on a page's content that page's own. It may come from a state,
`.scrollEdge($edge)`. Nothing is drawn while nothing passes under, so a header needs no ground of its own.

## Where platforms differ

- A Mac keeps its own edge under a sidebar's bar, and GNOME's flat bars show their shadow whatever is asked.
- On Windows, a page's bottom toolbar uses the same acrylic as a bottom inset for `.automatic`
  and `.hard` while more content remains below. Each pane follows its own scroll position.

## On each host

Layer: `adaptive`. Every base host presents it by its platform's conventions, keeping StateUI's state contract.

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
<thead><tr><th>Host</th><th>Created</th><th>Members (2)</th><th>Realization</th></tr></thead>
<tbody><tr></tr><tr><td>AppKit</td><td align="center">✅</td><td>1 ✅ · 1 ☑️</td><td>structure</td></tr></tbody>
<tbody><tr></tr><tr><td>UIKit</td><td align="center">✅</td><td>2 ✅</td><td>structure</td></tr></tbody>
<tbody><tr></tr><tr><td>Android Views</td><td align="center">✅</td><td>2 ✅</td><td>structure</td></tr></tbody>
<tbody><tr></tr><tr><td>WinUI 3</td><td align="center">✅</td><td>2 ✅</td><td>structure</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2">GTK 4</td><td align="center">✓</td><td>1 ☑️ · 1 ✓</td><td>structure</td></tr>
<tr><td colspan="3">only through the host's own: read the edge under an inset: the ground the host's layer draws: GTK's snapshot holds none of it</td></tr></tbody>
<tbody><tr></tr><tr><td>Web</td><td align="center">✅</td><td>2 ✅</td><td>structure</td></tr></tbody>
</table>

Declared in `lib/StateUI/Core/Sources/Contracts/Elements/Slots/ScrollEdgeContract.swift`.

## ScrollEdge's own members

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `edges` | `.scrollEdge(_:at:)` | `SafeAreaEdges` | The edges it names, the start and the end as its view lays out. |
| `look` | `.scrollEdge(_:at:)` | `ScrollEdgeLook`: `.automatic`, `.hard`, `.none` | How rows passing them show. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.

How far each platform takes them:

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td rowspan="2"><code>edges</code></td><td>property</td><td><code>SafeAreaEdges</code></td><td>stateUI</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✓</td><td align="center">✅</td></tr>
<tr><td colspan="9">GTK 4: only through the host's own: read the edge under an inset: the ground the host's layer draws: GTK's snapshot holds none of it</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>look</code></td><td>property</td><td><code>ScrollEdgeLook</code></td><td>adaptive</td><td align="center">☑️</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">☑️</td><td align="center">✅</td></tr>
<tr><td colspan="9">AppKit: No edge under a sidebar's bar: macOS keeps its own over what scrolls under it.<br>GTK 4: No edge under a bar: GNOME's flat bars show their shadow while the content scrolls.</td></tr></tbody>
</table>
