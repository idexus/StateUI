<!-- Rendered by ControlDictionaryTests from the contracts and the verdicts each host's runs of its tests wrote under lib/StateUI/exports/marks: STATEUI_UPDATE_DOCS=1 swift test --filter ControlDictionaryTests writes it again. -->

# TextInput

What every field a user types into has: the text's limits and caret, the keyboard it asks for, and the placeholder shown while it is empty.

```swift
@State var email = ""

TextField($email)
    .placeholder("name@example.com")
    .inputPurpose(.email)
    .maximumLength(80)
```

Wears: [View](View.md) · [FocusElement](FocusElement.md) · [PlaceholderElement](PlaceholderElement.md)

Worn by: [SearchField](../SearchField.md) · [TextEditor](../TextEditor.md) · [TextField](../TextField.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Tiers/TextInputContract.swift`.

How each of them realizes these members is on its own page.

| Member | Kind | Value | Layer |
| --- | --- | --- | --- |
| `cursorPosition` | property | `Int` | native |
| `inputPurpose` | property | `InputPurpose` | adaptive |
| `isReadOnly` | property | `Bool` | native |
| `isSpellCheckEnabled` | property | `Bool` | native |
| `isTextPredictionEnabled` | property | `Bool` | native |
| `maximumLength` | property | `Int` | native |
| `placeholderColor` | property | `Color` | native |
| `selection` | property | `TextSelection` | native |
| `selectionChanged` | event | `TextSelection` | native |
| `selectionLength` | property | `Int` | native |
| `onTextChanged` (`textChanged`) | event | `String` | native |
