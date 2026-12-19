<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# KeyboardElement

A field the user types into, which hears the keys it takes while it holds the keyboard.

```swift
@State var query = ""
@State var row = 0

TextField($query)
    .onKeyPressed([.upArrow, .downArrow]) { press in
        row += press.key == .upArrow ? -1 : 1
    }
```

Worn by: [SearchField](../SearchField.md) · [SplitDivider](../SplitDivider.md) · [TextEditor](../TextEditor.md) · [TextField](../TextField.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/KeyboardElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Kind | Value | Layer |
| --- | --- | --- | --- |
| `onKeyPressed` (`keyPressed`) | event | `(Key, KeyModifiers)` | native |
| `keysTaken` | property | `[Key]` | structure |
