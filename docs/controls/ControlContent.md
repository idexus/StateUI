<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# ControlContent

The views a control stands in place of its words and picture.

```swift
@State var opened = 0

Button("My account") {
    opened += 1
} content: {
    HStack {
        Text("My account")
        Spacer()
        Image(.forward)
    }
}
```

## When to write it

`content:` stands views of your own in a button, a toggle or a link in place of its words: a card, a row with two lines,
a preview. The control stays one control, with its action, its press and its name.

```swift
struct PlanCard: View {
    @State private var chosen = false

    var body: some View {
        Toggle("Team plan", isOn: $chosen) {
            VStack {
                Text("Team").font(.headline)
                Text("Up to 20 people").font(.caption)
            }
            .padding(12)
        }
        .kind(.button)
    }
}
```

The words before it, "Team plan", are what a screen reader says and what a menu or a bar shows, where the content is not
made. What the content shows beyond them - a value chosen - a screen reader hears by `.accessibilityValue`.

## What it holds

Views that only show: words, pictures, shapes and the layouts around them. A control, a view hearing a gesture and
selectable words are left out, and the log names them.

A part of it can follow the control's state, with nothing made again:

```swift
@State var opened = 0

Button("Details") {
    opened += 1
} content: {
    HStack {
        Text("Details")
        Spacer()
        Image(.forward)
            .controlState(.pressed, of: Button.self) { $0.opacity(0.4) }
    }
}
```

| On | A part may follow |
| --- | --- |
| a `Button` | `.pressed`, `.hovered`, `.disabled` |
| a `Toggle` | `.on`, `.off`, `.hovered`, `.disabled`; never a press, which no platform reports of a toggle |

- A button's first closure is always its action: views written there show nothing.
- Words from a state stand in a text of the same state: `Button($title, action: open) { Text($title) }`.
- A toggle made without words takes no content. A link's color and underline are its content's own.

For words with a picture beside them write a [Label](Label.md) in `label:` instead: every platform then places it its own way, in a
menu and on a bar too.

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
<tbody><tr></tr><tr><td>AppKit</td><td align="center">✅</td><td></td><td>structure: a layout inside the host's <code>NSButton</code></td></tr></tbody>
<tbody><tr></tr><tr><td>UIKit</td><td align="center">✅</td><td></td><td>structure: a layout inside <code>UIButton</code></td></tr></tbody>
<tbody><tr></tr><tr><td>Android Views</td><td align="center">✅</td><td></td><td>structure: a layout holding the <code>Button</code> and, over it, the content</td></tr></tbody>
<tbody><tr></tr><tr><td>WinUI 3</td><td align="center">✅</td><td></td><td>structure: the <code>Button</code>'s own <code>Content</code></td></tr></tbody>
<tbody><tr></tr><tr><td>GTK 4</td><td align="center">✅</td><td></td><td>structure: the button's own child</td></tr></tbody>
<tbody><tr></tr><tr><td>Web</td><td align="center">✅</td><td></td><td>structure: a child of the <code>&lt;button&gt;</code></td></tr></tbody>
</table>

Declared in `lib/StateUI/Core/Sources/Contracts/Elements/Slots/ControlContentContract.swift`.

## ControlContent's own members

ControlContent declares no members of its own.
