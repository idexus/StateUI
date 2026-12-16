<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# TextualElement

What every element drawing its words itself has: the case they are drawn in, their color, and the words.

```swift
@State var step = 1

Button("Continue") { step += 1 }
    .textCase(.uppercase)
```

Wears: [TextColorElement](TextColorElement.md) · [TextElement](TextElement.md)

Worn by: [Button](../Button.md) · [SearchField](../SearchField.md) · [Text](../Text.md) · [TextEditor](../TextEditor.md) · [TextField](../TextField.md) · [TextSpan](../TextSpan.md) · [Toggle](../Toggle.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/TextualElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Kind | Value | Layer |
| --- | --- | --- | --- |
| `textCase` | property | `TextCase` | native |
