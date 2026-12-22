<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# ScrollEdge

A view's word on how rows scrolling past some edges of its room show where a bar or an inset stands over them - the nearest view naming an edge says it. It has no view of its own.

```swift
Grid { ScrollView { Text("Messages") } }
    .ignoresSafeArea(.vertical)
    .scrollEdge(.hard, at: .top)
```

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

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td rowspan="2"><code>edges</code></td><td>property</td><td><code>SafeAreaEdges</code></td><td>stateUI</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✓</td><td align="center">✅</td></tr>
<tr><td colspan="9">GTK 4: only through the host's own: read the edge under an inset: the ground the host's layer draws: GTK's snapshot holds none of it</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>treatment</code></td><td>property</td><td><code>ScrollEdgeTreatment</code></td><td>adaptive</td><td align="center">☑️</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">☑️</td><td align="center">✅</td></tr>
<tr><td colspan="9">AppKit: No edge under a sidebar's bar: macOS keeps its own over what scrolls under it.<br>GTK 4: No edge under a bar: GNOME's flat bars show their shadow while the content scrolls.</td></tr></tbody>
</table>
