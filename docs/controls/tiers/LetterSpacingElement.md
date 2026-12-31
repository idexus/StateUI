<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# LetterSpacingElement

The space between the letters of words an element draws as written - a text, a button's caption, a run.

```swift
@State var step = 1

Button("Continue") { step += 1 }
    .letterSpacing(1.5)
```

## Letters set apart

Points added between letters. A little helps small capitals and short headings; running text needs none:

```swift
VStack {
    Text("Chapter one").textCase(.uppercase).letterSpacing(2).font(.caption)
    Text {
        TextSpan("Code ")
        TextSpan("7F3K").letterSpacing(4)
    }
}
.spacing(4)
```

From a state, `.letterSpacing($gap)`, it animates to each new value.

## Where platforms differ

- Android spaces the letters of a whole text or a button, never of one run.

## Its members

Worn by: [Button](../Button.md) · [Text](../Text.md) · [TextSpan](../TextSpan.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/LetterSpacingElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `letterSpacing` | `.letterSpacing(_:)` | `Double` | The space between the letters. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
