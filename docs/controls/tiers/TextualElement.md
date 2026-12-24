<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# TextualElement

What every element drawing its words itself has: the case they are drawn in, their color, and the words.

```swift
@State var step = 1

Button("Continue") { step += 1 }
    .textCase(.uppercase)
```

## In one case

`.textCase(.uppercase)` or `.lowercase` draws the words in one case, and your words stay as you wrote them. A field
turns what is typed into the case and the state holds it so:

```swift
@State var code = ""

VStack {
    Text("Serial number").textCase(.uppercase).font(.caption)
    TextField($code).placeholder("ab-1234").textCase(.uppercase)
    Text("The state holds \(code)")
}
.spacing(8)
```

`.none`, unless said, draws them as written. Write headings as they read in a sentence and let `textCase` draw them:
a word typed in capitals stays so everywhere it is used.

## Its members

Wears: [TextColorElement](TextColorElement.md) · [TextElement](TextElement.md)

Worn by: [Button](../Button.md) · [SearchField](../SearchField.md) · [Text](../Text.md) · [TextEditor](../TextEditor.md) · [TextField](../TextField.md) · [TextSpan](../TextSpan.md) · [Toggle](../Toggle.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/TextualElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `textCase` | `.textCase(_:)` | `TextCase`: `.lowercase`, `.none`, `.uppercase` | Whether the words are drawn as written or in one case throughout. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
