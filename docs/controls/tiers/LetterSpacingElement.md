<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# LetterSpacingElement

The space between the letters of words an element draws as written - a text, a button's caption, a run.

```swift
@State var step = 1

Button("Continue") { step += 1 }
    .letterSpacing(1.5)
```

Worn by: [Button](../Button.md) · [Text](../Text.md) · [TextSpan](../TextSpan.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/LetterSpacingElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Kind | Value | Layer |
| --- | --- | --- | --- |
| `letterSpacing` | property | `Double` | native |
