<!-- Rendered by ControlDictionaryTests from the contracts and the verdicts each host's runs of its tests wrote under lib/StateUI/exports/marks: STATEUI_UPDATE_DOCS=1 swift test --filter ControlDictionaryTests writes it again. -->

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
