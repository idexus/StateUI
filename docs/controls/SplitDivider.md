<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# SplitDivider

The adjustable boundary between two adjacent panels. A split creates each divider and supplies its keyboard, pointer and accessibility behavior. The split's `.divider` builder supplies the passive drawing inside it.

```swift
SplitView(.vertical) {
    Text("Preview")
    Text("Output")
}
.dividerThickness(8)
.divider { divider in
    let resting: Color = divider.isHovered ? .lightGray : .gray
    Capsule()
        .fill(divider.isResizing ? Color(hex: 0x90EE90) : resting)
        .width(24).height(3)
}
```

## A look of your own

Use `.divider` on a [SplitView](SplitView.md) to draw each divider. The split handles dragging, keyboard
input and accessibility. Your closure receives a `SplitDividerContext` describing the current state.

```swift
SplitView(.horizontal) {
    Text("Source")
    Text("Preview")
}
.dividerThickness(10)
.divider { divider in
    Capsule()
        .fill(divider.isResizing ? .accent : .gray)
        .width(3)
        .height(24)
        .opacity(divider.isRevealed ? 1 : 0)
}
.height(160)
```

| Property | Meaning |
| --- | --- |
| `isHovered` | the pointer is over the divider |
| `isFocused` | the divider has keyboard focus |
| `isResizing` | the user is resizing the panels |
| `isRevealed` | the split is showing its divider hints |
| `isAdjustable` | the neighboring panels can change size |
| `orientation` | the direction of the divider itself. A horizontal split has vertical dividers |

The three ready looks need no drawing: `.dividerLook(.line)`, `.capsule`, `.dots`.

## On each host

Layer: `adaptive`. Every base host presents it by its platform's conventions, keeping StateUI's state contract.

Inherits: [KeyboardElement](tiers/KeyboardElement.md) · [FocusElement](tiers/FocusElement.md)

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
<thead><tr><th>Host</th><th>Created</th><th>Members (7)</th><th>Realization</th></tr></thead>
<tbody><tr></tr><tr><td>AppKit</td><td align="center">✅</td><td>6 ✅ · 1 ✓</td><td>adjustable AppKit separator</td></tr></tbody>
<tbody><tr></tr><tr><td>UIKit</td><td align="center">✅</td><td>4 ✅ · 3 ✓</td><td>adjustable UIKit view</td></tr></tbody>
<tbody><tr></tr><tr><td>Android Views</td><td align="center">✅</td><td>5 ✅ · 2 ✓</td><td>adjustable Android view</td></tr></tbody>
<tbody><tr></tr><tr><td>WinUI 3</td><td align="center">✅</td><td>6 ✅ · 1 ✓</td><td>adjustable WinUI control</td></tr></tbody>
<tbody><tr></tr><tr><td>GTK 4</td><td align="center">✅</td><td>5 ✅ · 2 ✓</td><td>adjustable GTK widget</td></tr></tbody>
<tbody><tr></tr><tr><td>Web</td><td align="center">✅</td><td>7 ✅</td><td>ARIA separator</td></tr></tbody>
</table>

Declared in `lib/StateUI/Core/Sources/Contracts/Elements/Layouts/SplitDividerContract.swift`.

## SplitDivider's own members

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td rowspan="2"><code>after</code></td><td>property</td><td><code>ElementID</code></td><td>structure</td><td align="center">✓</td><td align="center">✓</td><td align="center">✅</td><td align="center">✓</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: pan on SplitDivider: handed to the host's recognizer or handler, no NSEvent sent<br>UIKit: only through the host's own: pan on SplitDivider: the view's listening handed the recognizer's states, no touch sent<br>WinUI 3: only through the host's own: pan on SplitDivider: the relay's report of the press dragged handed to the host, no pointer sent</td></tr></tbody>
<tbody><tr></tr><tr><td><code>contextChanged</code></td><td>event</td><td><code>SplitDividerContext</code></td><td>stateUI</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
</table>

## From [KeyboardElement](tiers/KeyboardElement.md)

Reports specific keys pressed while the element has keyboard focus.

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td rowspan="2"><code>keyPressed</code></td><td>event</td><td><code>(Key, KeyModifiers)</code></td><td>native</td><td align="center">✅</td><td align="center">✓</td><td align="center">✓</td><td align="center">✅</td><td align="center">✓</td><td align="center">✅</td></tr>
<tr><td colspan="9">UIKit: only through the host's own: pressKeys on SplitDivider: the window's or the main menu's key command performed, no key pressed<br>Android Views: only through the host's own: pressKeys on SplitDivider: the key event no view took handed to the host as the application's activity hands it<br>GTK 4: only through the host's own: pressKeys on SplitDivider: the shortcut controller's action run, no key event</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>keysTaken</code></td><td>property</td><td><code>[Key]</code></td><td>structure</td><td align="center">✅</td><td align="center">✓</td><td align="center">✓</td><td align="center">✅</td><td align="center">✓</td><td align="center">✅</td></tr>
<tr><td colspan="9">UIKit: only through the host's own: pressKeys on SplitDivider: the window's or the main menu's key command performed, no key pressed<br>Android Views: only through the host's own: pressKeys on SplitDivider: the key event no view took handed to the host as the application's activity hands it<br>GTK 4: only through the host's own: pressKeys on SplitDivider: the shortcut controller's action run, no key event</td></tr></tbody>
</table>

## From [FocusElement](tiers/FocusElement.md)

An element that takes the keyboard focus itself - a field, a button, a list - and so holds the keyboard.

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td><code>focus</code></td><td>act</td><td><code>() -&gt; Bool</code></td><td>adaptive</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
<tbody><tr></tr><tr><td><code>isFocusedChanged</code></td><td>event</td><td><code>Bool</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
<tbody><tr></tr><tr><td><code>unfocus</code></td><td>act</td><td><code>() -&gt; Void</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
</table>
