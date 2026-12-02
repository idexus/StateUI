<!-- Rendered by ControlDictionaryTests from the contracts and the verdicts each host's runs of its tests wrote under lib/StateUI/exports/marks: STATEUI_UPDATE_DOCS=1 swift test --filter ControlDictionaryTests writes it again. -->

# DividedElement

What divides its room into panels the user resizes: the room each divider takes between neighboring panels.

```swift
SplitView(.horizontal) {
    Text("Source")
    Text("Preview")
}
.dividerThickness(10)
```

Worn by: [SplitView](../SplitView.md) · [SplitWorkspace](../SplitWorkspace.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/DividedElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Kind | Value | Layer |
| --- | --- | --- | --- |
| `dividerThickness` | property | `Double` | stateUI |
| `dividerStyle` | property | `SplitDividerStyle` | stateUI |
