<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# TextInput

What every field a user types into has: the text's limits and selection, the keyboard it asks for, and the placeholder shown while it is empty.

```swift
@State var email = ""
@State var selected = 0

TextField($email)
    .placeholder("name@example.com")
    .inputPurpose(.email)
    .maximumLength(80)
    .onSelectionChanged { selected = $0.count }
```

Wears: [View](View.md) · [FocusElement](FocusElement.md) · [KeyboardElement](KeyboardElement.md) · [PlaceholderElement](PlaceholderElement.md)

Worn by: [SearchField](../SearchField.md) · [TextEditor](../TextEditor.md) · [TextField](../TextField.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Tiers/TextInputContract.swift`.

How each of them realizes these members is on its own page.

| Member | Kind | Value | Layer |
| --- | --- | --- | --- |
| `inputPurpose` | property | `InputPurpose` | adaptive |
| `isReadOnly` | property | `Bool` | native |
| `isSpellCheckEnabled` | property | `Bool` | native |
| `isTextPredictionEnabled` | property | `Bool` | native |
| `maximumLength` | property | `Int` | native |
| `placeholderColor` | property | `Color` | native |
| `selection` | property | `TextSelection` | native |
| `onSelectionChanged` (`selectionChanged`) | event | `TextSelection` | native |
| `onTextChanged` (`textChanged`) | event | `String` | native |
