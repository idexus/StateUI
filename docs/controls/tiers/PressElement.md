<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# PressElement

What a control held down and let go of reports: a button, a slider, a bar's button.

```swift
@State var signedIn = true

Text("Inbox")
    .toolbar {
        Button("Sign out") { signedIn = false }
            .shape(.roundedRectangle(12))
            .controlState(.pressed) { $0.background(.lightGray) }
    }
```

## While it is held

`.onPressed` runs as the press begins and `.onReleased` as it ends, wherever the pointer ends up. They are for what
lasts as long as the press: a recording, a preview, a value to save once the hand lets go.

```swift
@State var level = 0.5
@State var saved = 0.5
@State var recording = false
@State var takes = 0

VStack {
    Button(recording ? "Recording" : "Hold to record, \(takes) so far") { takes += 1 }
        .onPressed { recording = true }
        .onReleased { recording = false }
    Slider($level)
        .onReleased { saved = level }
    Text("Saved \(saved)")
}
.spacing(8)
```

A command belongs in the button's action, which runs only when the press ends on the button: the user who slides
away has changed their mind. How it looks while held is `.controlState(.pressed)`, with no handler:
`.controlState(.pressed) { $0.opacity(0.7) }`. A press held for its own meaning, on any view, is `.onLongPressed`
([long press](../../interface/gestures.md#long-press)).

## Where platforms differ

- GNOME and Windows do not tell that a slider is held: save in `.onValueChanged`, or a moment after the last
  change, `.onChanged(level, policy: .cancelPrevious)` with a `Task.sleep` first.
- On a bar or in a menu a button has its action alone: with either of these two written on it, it is left out, and the
  log says so. Its pressed look is the platform's there; in a browser a bar's button takes
  `.controlState(.pressed)` too.

## Its members

Worn by: [Button](../Button.md) · [Slider](../Slider.md) · [ToolbarButton](../ToolbarButton.md) · [ToolbarToggle](../ToolbarToggle.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/PressElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `pressed` | `.onPressed` |  | A press began on it: a finger, a pen or a mouse button went down. |
| `released` | `.onReleased` |  | The press ended, wherever the pointer ended up. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
