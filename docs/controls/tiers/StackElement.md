<!-- Rendered by ControlDictionaryTests from the contracts and the verdicts each host's runs of its tests wrote under lib/StateUI/exports/marks: STATEUI_UPDATE_DOCS=1 swift test --filter ControlDictionaryTests writes it again. -->

# StackElement

Placement along a stack's axis and across its wrapped lines.

```swift
Stack(.horizontal) {
    Button("Cancel")
    Button("Save")
}
.spacing(8)
```

Wears: [Layout](Layout.md)

Worn by: [Stack](../Stack.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Tiers/StackElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Kind | Value | Layer |
| --- | --- | --- | --- |
| `lineAlignment` | property | `TextAlignment` | stateUI |
| `lineSpacing` | property | `Double` | stateUI |
| `spacing` | property | `Double` | native |
| `wraps` | property | `Bool` | stateUI |
