<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# TextAlignmentElement

Where text sits across the space its own element was given.

```swift
@State var amount = ""

TextField($amount)
    .textAlignment(horizontal: .end)
```

Wears: [VisualElement](VisualElement.md)

Worn by: [Picker](../Picker.md) · [SearchField](../SearchField.md) · [Text](../Text.md) · [TextEditor](../TextEditor.md) · [TextField](../TextField.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/TextAlignmentElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Kind | Value | Layer |
| --- | --- | --- | --- |
| `horizontalTextAlignment` | property | `TextAlignment` | native |
