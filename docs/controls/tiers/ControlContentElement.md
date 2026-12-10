<!-- Rendered by ControlDictionaryTests from the contracts and the verdicts each host's runs of its tests wrote under lib/StateUI/exports/marks: STATEUI_UPDATE_DOCS=1 swift test --filter ControlDictionaryTests writes it again. -->

# ControlContentElement

What a control standing an author's views in place of its words and picture has - a button's, a toggle's, a link's.

```swift
@State var opened = 0

Button("My account") { opened += 1 }
    .content {
        HStack {
            Text("My account")
            Image(.platform(.forward))
                .controlState(.pressed, of: Button.self) { $0.opacity(0.5) }
        }
    }
```

Worn by: [Button](../Button.md) · [Link](../Link.md) · [Toggle](../Toggle.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/ControlContentElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Kind | Value | Layer |
| --- | --- | --- | --- |
| `showsContent` | property | `Bool` | adaptive |
