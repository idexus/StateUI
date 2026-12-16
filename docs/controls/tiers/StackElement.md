<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# StackElement

Placement along a stack's axis and across its wrapped lines.

```swift
@State var answer = ""

Stack(.horizontal) {
    Button("Cancel") { answer = "cancel" }
    Button("Save") { answer = "save" }
}
.spacing(8)
```

Wears: [LayoutElement](LayoutElement.md)

Worn by: [Stack](../Stack.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Tiers/StackElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Kind | Value | Layer |
| --- | --- | --- | --- |
| `lineAlignment` | property | `TextAlignment` | stateUI |
| `lineSpacing` | property | `Double` | stateUI |
| `spacing` | property | `Double` | native |
| `wraps` | property | `Bool` | stateUI |
