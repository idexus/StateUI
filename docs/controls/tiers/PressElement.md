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

Worn by: [Button](../Button.md) · [Slider](../Slider.md) · [ToolbarButton](../ToolbarButton.md) · [ToolbarToggle](../ToolbarToggle.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/PressElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Kind | Value | Layer |
| --- | --- | --- | --- |
| `onPressed` (`pressed`) | event |  | native |
| `onReleased` (`released`) | event |  | native |
