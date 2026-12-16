<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# DividedElement

What divides its room into panels the user resizes: the room each divider takes between neighboring panels.

```swift
SplitView(.horizontal) {
    Text("Source")
    Text("Preview")
}
.dividerThickness(10)
```

Worn by: [SplitView](../SplitView.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/DividedElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Kind | Value | Layer |
| --- | --- | --- | --- |
| `dividerThickness` | property | `Double` | stateUI |
| `dividerStyle` | property | `SplitDividerStyle` | stateUI |
