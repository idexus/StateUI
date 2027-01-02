<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# PressElement

Reports when a press begins and ends. A button can report a release even when the pointer has moved off the button and its action does not run.

```swift
@State var status = "Ready"
@State var count = 0

VStack {
    Button("Count") { count += 1 }
        .onPressed { status = "Pressed" }
        .onReleased { status = "Released" }
    Text($status)
    Text("Clicks: \(count)")
}
```

## While it is held

Use `.onPressed` to start a preview and `.onReleased` to end it, even if the pointer has moved off the
button. Keep the command itself in the button's action.

```swift
@State var previewing = false
@State var applied = false

VStack {
    Text("Sample").textColor(previewing || applied ? .firebrick : .gray)
    Button("Apply red") { applied = true }
        .onPressed { previewing = true }
        .onReleased { previewing = false }
    Button("Reset") { applied = false }
}
.spacing(8)
```

Hold **Apply red**, drag away and release. The text returns to gray. Press and release on the button
and the text stays red until you press **Reset**.

For a visual change to the button itself, use `.controlState(.pressed) { $0.opacity(0.7) }`.
For an action after a delay, use [`.onLongPressed`](../../interface/gestures.md#long-press).

## Where platforms differ

- On Windows and GNOME, sliders do not report presses or releases. Save each user change in
  `.onValueChanged` or use [`.onChanged` with `debounce:`](../../interface/composition-and-identity.md#waiting-for-a-pause)
  to save after changes stop.
- A menu or toolbar omits a button with `.onPressed` or `.onReleased` and logs the reason.
  Use the button's action there. On the Web a toolbar button also accepts `.controlState(.pressed)`.

## Its members

Worn by: [Button](../Button.md) · [Slider](../Slider.md) · [ToolbarButton](../ToolbarButton.md) · [ToolbarToggle](../ToolbarToggle.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/PressElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `pressed` | `.onPressed` |  | A press began on it: a finger, a pen or a mouse button went down. |
| `released` | `.onReleased` |  | The press ended, wherever the pointer ended up. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
